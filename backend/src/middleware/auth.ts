import { Request, Response, NextFunction } from 'express';
import { verifyToken, TokenPayload } from '../utils/jwt';
import { prisma } from '../lib/prisma';

export interface AuthenticatedRequest extends Request {
  user?: TokenPayload;
}

// A valid JWT is not enough: the account behind it may since have been
// suspended or deleted. The lookup is cached briefly so most requests skip it.
// shortcut: per-process cache — revocation takes up to ACCOUNT_CACHE_MS on
// other instances; move to a shared store (e.g. Redis) when running several.
const ACCOUNT_CACHE_MS = 60_000;
const accountCache = new Map<string, { active: boolean; checkedAt: number }>();

async function isAccountActive(user: TokenPayload): Promise<boolean> {
  // Anything else (e.g. an admin login step token, which has no role) is not a session.
  if (user.role !== 'WORKER' && user.role !== 'CLIENT' && user.role !== 'ADMIN') return false;

  const key = `${user.role}:${user.userId}`;
  const cached = accountCache.get(key);
  if (cached && Date.now() - cached.checkedAt < ACCOUNT_CACHE_MS) return cached.active;

  let active: boolean;
  if (user.role === 'ADMIN') {
    active = !!(await prisma.admin.findUnique({ where: { id: user.userId }, select: { active: true } }))?.active;
  } else {
    const account =
      user.role === 'WORKER'
        ? await prisma.worker.findUnique({ where: { id: user.userId }, select: { suspended: true } })
        : await prisma.client.findUnique({ where: { id: user.userId }, select: { suspended: true } });
    active = !!account && !account.suspended;
  }
  accountCache.set(key, { active, checkedAt: Date.now() });
  return active;
}

// Call after suspending, unsuspending or deleting an account so the change applies at once.
export function forgetAccountStatus(userId: string): void {
  for (const key of accountCache.keys()) {
    if (key.endsWith(`:${userId}`)) accountCache.delete(key);
  }
}

export function requireAuth(req: AuthenticatedRequest, res: Response, next: NextFunction): void {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Missing or invalid Authorization header' });
    return;
  }

  const token = header.slice('Bearer '.length);

  let user: TokenPayload;
  try {
    user = verifyToken(token);
  } catch {
    res.status(401).json({ error: 'Invalid or expired token' });
    return;
  }

  isAccountActive(user)
    .then((active) => {
      if (!active) {
        res.status(401).json({ error: 'This account is suspended or no longer exists' });
        return;
      }
      req.user = user;
      next();
    })
    .catch(next);
}
