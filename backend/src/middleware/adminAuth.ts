import { Response, NextFunction } from 'express';
import { AuthenticatedRequest } from './auth';
import { prisma } from '../lib/prisma';

export interface AdminRequest extends AuthenticatedRequest {
  admin?: { id: string; role: 'SUPER_ADMIN' | 'MODERATOR' };
}

// The JWT only proves the admin once logged in; re-check the row so a deactivated admin loses access at once.
export function requireAdminAuth(req: AdminRequest, res: Response, next: NextFunction): void {
  if (req.user?.role !== 'ADMIN') {
    res.status(403).json({ error: 'Admin access required' });
    return;
  }
  prisma.admin
    .findUnique({ where: { id: req.user.userId }, select: { id: true, role: true, active: true } })
    .then((admin) => {
      if (!admin || !admin.active) {
        res.status(403).json({ error: 'Admin access required' });
        return;
      }
      req.admin = { id: admin.id, role: admin.role };
      next();
    })
    .catch(next);
}
