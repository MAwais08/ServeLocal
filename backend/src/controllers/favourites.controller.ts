import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const addFavouriteSchema = z.object({ workerId: z.string().uuid() });

export async function addFavourite(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = addFavouriteSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  try {
    const favourite = await prisma.favourite.create({
      data: { clientId, workerId: parseResult.data.workerId },
    });
    res.status(201).json(favourite);
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'This worker is already in your favourites' });
      return;
    }
    throw error;
  }
}

export async function listFavourites(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const favourites = await prisma.favourite.findMany({ where: { clientId }, orderBy: { createdAt: 'desc' } });

  res.status(200).json({ favourites });
}

export async function removeFavourite(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { workerId } = req.params;

  await prisma.favourite.deleteMany({ where: { clientId, workerId } });

  res.status(204).send();
}
