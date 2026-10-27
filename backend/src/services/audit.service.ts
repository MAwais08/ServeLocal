import { prisma } from '../lib/prisma';

// Best effort: a failed audit write must never fail the admin action it describes.
export async function audit(
  adminId: string | undefined,
  action: string,
  targetType?: string,
  targetId?: string,
  meta?: Record<string, unknown>,
): Promise<void> {
  try {
    await prisma.auditLog.create({
      data: { adminId: adminId ?? null, action, targetType, targetId, meta: meta as object | undefined },
    });
  } catch (err) {
    console.warn('audit log write failed', err);
  }
}
