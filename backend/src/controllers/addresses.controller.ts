import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const kindSchema = z.enum(['HOME', 'WORK', 'OTHER']);

const createAddressSchema = z.object({
  kind: kindSchema.default('HOME'),
  label: z.string().min(1).max(50),
  line: z.string().min(1).max(300),
  isDefault: z.boolean().optional(),
});

const updateAddressSchema = z.object({
  kind: kindSchema.optional(),
  label: z.string().min(1).max(50).optional(),
  line: z.string().min(1).max(300).optional(),
});

function requireClient(req: AuthenticatedRequest, res: Response): string | null {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return null;
  }
  if (req.user?.role !== 'CLIENT') {
    res.status(403).json({ error: 'Only clients have saved addresses' });
    return null;
  }
  return userId;
}

export async function listAddresses(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = requireClient(req, res);
  if (!clientId) return;

  const addresses = await prisma.address.findMany({
    where: { clientId },
    orderBy: [{ isDefault: 'desc' }, { createdAt: 'asc' }],
  });

  res.status(200).json({ addresses });
}

export async function createAddress(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = requireClient(req, res);
  if (!clientId) return;

  const parseResult = createAddressSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }
  const { kind, label, line, isDefault } = parseResult.data;

  const existingCount = await prisma.address.count({ where: { clientId } });
  // The first address a client saves is always the default, regardless of
  // what the request asked for — there must always be exactly one default
  // once at least one address exists.
  const shouldBeDefault = existingCount === 0 || isDefault === true;

  const address = await prisma.$transaction(async (tx) => {
    if (shouldBeDefault) {
      await tx.address.updateMany({ where: { clientId, isDefault: true }, data: { isDefault: false } });
    }
    return tx.address.create({
      data: { clientId, kind, label, line, isDefault: shouldBeDefault },
    });
  });

  res.status(201).json(address);
}

export async function updateAddress(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = requireClient(req, res);
  if (!clientId) return;

  const { id } = req.params;
  const existing = await prisma.address.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Address not found' });
    return;
  }
  if (existing.clientId !== clientId) {
    res.status(403).json({ error: 'Only the owner of this address can edit it' });
    return;
  }

  const parseResult = updateAddressSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const updated = await prisma.address.update({ where: { id }, data: parseResult.data });
  res.status(200).json(updated);
}

export async function deleteAddress(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = requireClient(req, res);
  if (!clientId) return;

  const { id } = req.params;
  const existing = await prisma.address.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Address not found' });
    return;
  }
  if (existing.clientId !== clientId) {
    res.status(403).json({ error: 'Only the owner of this address can delete it' });
    return;
  }

  await prisma.$transaction(async (tx) => {
    await tx.address.delete({ where: { id } });
    // If the deleted address was the default, promote the next-oldest
    // remaining address (if any) so there's never a client with saved
    // addresses and no default.
    if (existing.isDefault) {
      const next = await tx.address.findFirst({ where: { clientId }, orderBy: { createdAt: 'asc' } });
      if (next) {
        await tx.address.update({ where: { id: next.id }, data: { isDefault: true } });
      }
    }
  });

  res.status(200).json({ message: 'Address deleted' });
}

export async function setDefaultAddress(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = requireClient(req, res);
  if (!clientId) return;

  const { id } = req.params;
  const existing = await prisma.address.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Address not found' });
    return;
  }
  if (existing.clientId !== clientId) {
    res.status(403).json({ error: 'Only the owner of this address can set it as default' });
    return;
  }

  const updated = await prisma.$transaction(async (tx) => {
    await tx.address.updateMany({ where: { clientId, isDefault: true }, data: { isDefault: false } });
    return tx.address.update({ where: { id }, data: { isDefault: true } });
  });

  res.status(200).json(updated);
}
