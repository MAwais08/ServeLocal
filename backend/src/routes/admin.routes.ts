import { Router } from 'express';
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

export const adminRouter = Router();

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
