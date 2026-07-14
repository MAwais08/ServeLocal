import { Response, NextFunction } from 'express';
import { AuthenticatedRequest } from './auth';

export function requireAdminAuth(req: AuthenticatedRequest, res: Response, next: NextFunction): void {
  if (req.user?.role !== 'ADMIN') {
    res.status(403).json({ error: 'Admin access required' });
    return;
  }
  next();
}
