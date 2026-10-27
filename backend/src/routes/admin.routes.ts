import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { env } from '../config/env';
import { requireAuth } from '../middleware/auth';
import { requireAdminAuth } from '../middleware/adminAuth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  listWorkerVerifications,
  approveWorkerVerification,
  rejectWorkerVerification,
  suspendUser,
  unsuspendUser,
  listWorkers,
  listClients,
  createCategory,
  updateCategory,
  hideCategory,
  showCategory,
  listCategoriesWithStats,
  getRevenueSummary,
  getMonthlyRevenue,
  listTransactions,
} from '../controllers/admin.controller';
import {
  listDisputes,
  getDispute,
  updateDispute,
  addDisputeNote,
  resolveDispute,
} from '../controllers/adminDisputes.controller';
import { getDashboard } from '../controllers/adminDashboard.controller';
import { listTeam, setAdminActive, getMe } from '../controllers/adminTeam.controller';
import { adminLogin, adminVerify2fa } from '../controllers/adminAuth.controller';

export const adminRouter = Router();

// Unauthenticated entry points; account lockout in the controller backs this per-IP limit.
const authLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 20, standardHeaders: true, legacyHeaders: false, skip: () => env.nodeEnv !== 'production' });
adminRouter.post('/auth/login', authLimiter, asyncHandler(adminLogin));
adminRouter.post('/auth/verify-2fa', authLimiter, asyncHandler(adminVerify2fa));

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, asyncHandler(listWorkerVerifications));
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, asyncHandler(approveWorkerVerification));
adminRouter.post('/workers/:userId/reject', requireAuth, requireAdminAuth, asyncHandler(rejectWorkerVerification));
adminRouter.post('/users/:userId/suspend', requireAuth, requireAdminAuth, asyncHandler(suspendUser));
adminRouter.post('/users/:userId/unsuspend', requireAuth, requireAdminAuth, asyncHandler(unsuspendUser));
adminRouter.get('/users/workers', requireAuth, requireAdminAuth, asyncHandler(listWorkers));
adminRouter.get('/users/clients', requireAuth, requireAdminAuth, asyncHandler(listClients));
adminRouter.post('/categories', requireAuth, requireAdminAuth, asyncHandler(createCategory));
adminRouter.patch('/categories/:id', requireAuth, requireAdminAuth, asyncHandler(updateCategory));
adminRouter.post('/categories/:id/hide', requireAuth, requireAdminAuth, asyncHandler(hideCategory));
adminRouter.post('/categories/:id/show', requireAuth, requireAdminAuth, asyncHandler(showCategory));
adminRouter.get('/categories', requireAuth, requireAdminAuth, asyncHandler(listCategoriesWithStats));
adminRouter.get('/revenue/summary', requireAuth, requireAdminAuth, asyncHandler(getRevenueSummary));
adminRouter.get('/revenue/monthly', requireAuth, requireAdminAuth, asyncHandler(getMonthlyRevenue));
adminRouter.get('/revenue/transactions', requireAuth, requireAdminAuth, asyncHandler(listTransactions));
adminRouter.get('/disputes', requireAuth, requireAdminAuth, asyncHandler(listDisputes));
adminRouter.get('/disputes/:id', requireAuth, requireAdminAuth, asyncHandler(getDispute));
adminRouter.patch('/disputes/:id', requireAuth, requireAdminAuth, asyncHandler(updateDispute));
adminRouter.post('/disputes/:id/notes', requireAuth, requireAdminAuth, asyncHandler(addDisputeNote));
adminRouter.post('/disputes/:id/resolve', requireAuth, requireAdminAuth, asyncHandler(resolveDispute));
adminRouter.get('/dashboard', requireAuth, requireAdminAuth, asyncHandler(getDashboard));
adminRouter.get('/me', requireAuth, requireAdminAuth, asyncHandler(getMe));
adminRouter.get('/team', requireAuth, requireAdminAuth, asyncHandler(listTeam));
adminRouter.patch('/team/:id', requireAuth, requireAdminAuth, asyncHandler(setAdminActive));
