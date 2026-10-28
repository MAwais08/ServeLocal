import { Response } from 'express';
import { z } from 'zod';
import { DisputePriority, DisputeStatus, Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { forgetAccountStatus } from '../middleware/auth';
import { AdminRequest } from '../middleware/adminAuth';
import { audit } from '../services/audit.service';
import { notify } from '../services/notifications.service';
import { disputeLabel } from './disputes.controller';

const PAGE_SIZE = 20;

const listQuerySchema = z.object({
  status: z.nativeEnum(DisputeStatus).optional(),
  priority: z.nativeEnum(DisputePriority).optional(),
  q: z.string().trim().max(100).optional(),
  page: z.coerce.number().int().min(1).default(1),
});

const updateSchema = z.object({
  status: z.enum(['OPEN', 'IN_REVIEW']).optional(),
  priority: z.nativeEnum(DisputePriority).optional(),
  assignToMe: z.boolean().optional(),
});
const noteSchema = z.object({ body: z.string().trim().min(1).max(2000) });
const resolveSchema = z.object({
  resolutionNote: z.string().trim().min(5).max(2000),
  suspend: z.enum(['CLIENT', 'WORKER']).optional(),
});

export async function listDisputes(req: AdminRequest, res: Response): Promise<void> {
  const parsed = listQuerySchema.safeParse(req.query);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid query' });
    return;
  }
  const { status, priority, q, page } = parsed.data;

  const where: Prisma.DisputeWhereInput = { status, priority };
  if (q) {
    const num = Number(q.replace(/^d-?/i, ''));
    where.OR = [
      { description: { contains: q, mode: 'insensitive' } },
      ...(Number.isInteger(num) && num > 0 ? [{ number: num }] : []),
    ];
  }

  const [rows, total, grouped] = await Promise.all([
    prisma.dispute.findMany({
      where,
      // Priority enum order is LOW < MEDIUM < HIGH, so desc puts HIGH first.
      orderBy: status === 'RESOLVED' ? [{ createdAt: 'desc' }] : [{ priority: 'desc' }, { createdAt: 'desc' }],
      skip: (page - 1) * PAGE_SIZE, take: PAGE_SIZE }),
    prisma.dispute.count({ where }),
    prisma.dispute.groupBy({ by: ['status'], _count: { _all: true } }),
  ]);
  const counts: Record<string, number> = { OPEN: 0, IN_REVIEW: 0, RESOLVED: 0 };
  for (const g of grouped) counts[g.status] = g._count._all;

  const [clients, workers] = await Promise.all([
    prisma.client.findMany({ where: { id: { in: [...new Set(rows.map((r) => r.clientId))] } }, select: { id: true, fullName: true } }),
    prisma.worker.findMany({ where: { id: { in: [...new Set(rows.map((r) => r.workerId))] } }, select: { id: true, fullName: true } }),
  ]);
  const clientName = new Map(clients.map((c) => [c.id, c.fullName]));
  const workerName = new Map(workers.map((w) => [w.id, w.fullName]));

  res.json({
    counts,
    total,
    page,
    pageSize: PAGE_SIZE,
    disputes: rows.map((d) => ({
      id: d.id,
      label: disputeLabel(d.number),
      issueType: d.issueType,
      priority: d.priority,
      status: d.status,
      createdAt: d.createdAt,
      reporterRole: d.reporterId === d.clientId ? 'CLIENT' : 'WORKER',
      clientName: clientName.get(d.clientId) ?? null,
      workerName: workerName.get(d.workerId) ?? null,
    })),
  });
}

export async function getDispute(req: AdminRequest, res: Response): Promise<void> {
  const dispute = await prisma.dispute.findUnique({
    where: { id: req.params.id },
    include: {
      notes: { orderBy: { createdAt: 'asc' } },
      booking: {
        select: { id: true, scheduledAt: true, address: true, description: true, status: true, finalAmount: true, cashConfirmed: true },
      },
    },
  });
  if (!dispute) {
    res.status(404).json({ error: 'Dispute not found' });
    return;
  }
  const partySelect = { id: true, fullName: true, email: true, phone: true, suspended: true };
  const [client, worker] = await Promise.all([
    prisma.client.findUnique({ where: { id: dispute.clientId }, select: partySelect }),
    prisma.worker.findUnique({ where: { id: dispute.workerId }, select: partySelect }),
  ]);
  // Conversations store the pair in sorted order.
  const [one, two] = [dispute.clientId, dispute.workerId].sort();
  const conversation = await prisma.conversation.findUnique({
    where: { participantOneId_participantTwoId: { participantOneId: one, participantTwoId: two } },
    select: { id: true },
  });
  // Read-only transcript, last 200 messages, so a moderator can see what was agreed.
  const messages = conversation
    ? await prisma.message.findMany({
        where: { conversationId: conversation.id },
        orderBy: { createdAt: 'desc' },
        take: 200,
        select: { id: true, senderId: true, content: true, imageUrl: true, createdAt: true },
      })
    : [];

  res.json({
    id: dispute.id,
    label: disputeLabel(dispute.number),
    issueType: dispute.issueType,
    description: dispute.description,
    priority: dispute.priority,
    status: dispute.status,
    reporterRole: dispute.reporterId === dispute.clientId ? 'CLIENT' : 'WORKER',
    assignedAdminId: dispute.assignedAdminId,
    resolutionNote: dispute.resolutionNote,
    resolvedAt: dispute.resolvedAt,
    createdAt: dispute.createdAt,
    booking: dispute.booking,
    client,
    worker,
    notes: dispute.notes,
    transcript: messages.reverse(),
  });
}

export async function updateDispute(req: AdminRequest, res: Response): Promise<void> {
  const parsed = updateSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input' });
    return;
  }
  const existing = await prisma.dispute.findUnique({ where: { id: req.params.id } });
  if (!existing) {
    res.status(404).json({ error: 'Dispute not found' });
    return;
  }
  if (existing.status === 'RESOLVED') {
    res.status(409).json({ error: 'Dispute is already resolved' });
    return;
  }
  const { status, priority, assignToMe } = parsed.data;
  const updated = await prisma.dispute.update({
    where: { id: existing.id },
    data: { status, priority, ...(assignToMe ? { assignedAdminId: req.admin!.id } : {}) },
  });
  await audit(req.admin!.id, 'dispute.updated', 'dispute', existing.id, { status, priority, assignToMe });
  res.json({ id: updated.id, status: updated.status, priority: updated.priority, assignedAdminId: updated.assignedAdminId });
}

export async function addDisputeNote(req: AdminRequest, res: Response): Promise<void> {
  const parsed = noteSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input' });
    return;
  }
  const dispute = await prisma.dispute.findUnique({ where: { id: req.params.id }, select: { id: true } });
  if (!dispute) {
    res.status(404).json({ error: 'Dispute not found' });
    return;
  }
  const note = await prisma.disputeNote.create({ data: { disputeId: dispute.id, adminId: req.admin!.id, body: parsed.data.body } });
  res.status(201).json(note);
}

export async function resolveDispute(req: AdminRequest, res: Response): Promise<void> {
  const parsed = resolveSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input' });
    return;
  }
  const existing = await prisma.dispute.findUnique({ where: { id: req.params.id } });
  if (!existing) {
    res.status(404).json({ error: 'Dispute not found' });
    return;
  }
  if (existing.status === 'RESOLVED') {
    res.status(409).json({ error: 'Dispute is already resolved' });
    return;
  }
  const { resolutionNote, suspend } = parsed.data;

  const updated = await prisma.dispute.update({
    where: { id: existing.id },
    data: {
      status: 'RESOLVED',
      resolutionNote,
      resolvedAt: new Date(),
      assignedAdminId: existing.assignedAdminId ?? req.admin!.id,
    },
  });

  if (suspend) {
    const suspendedId = suspend === 'CLIENT' ? existing.clientId : existing.workerId;
    if (suspend === 'CLIENT') await prisma.client.update({ where: { id: suspendedId }, data: { suspended: true } });
    else await prisma.worker.update({ where: { id: suspendedId }, data: { suspended: true } });
    forgetAccountStatus(suspendedId);
    await audit(req.admin!.id, 'user.suspended', suspend.toLowerCase(), suspendedId, { reason: `dispute ${disputeLabel(existing.number)}` });
  }
  await audit(req.admin!.id, 'dispute.resolved', 'dispute', existing.id, { suspended: suspend ?? null });

  for (const partyId of new Set([existing.clientId, existing.workerId])) {
    void notify(partyId, {
      type: 'dispute_resolved',
      title: `Report ${disputeLabel(existing.number)} resolved`,
      body: resolutionNote,
      data: { disputeId: existing.id },
    });
  }
  res.json({ id: updated.id, status: updated.status, resolutionNote: updated.resolutionNote });
}
