import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  startCheckout,
  getMySubscription,
  listInvoices,
  cancelSubscription,
  startMockTrial,
} from '../controllers/subscriptions.controller';

export const subscriptionsRouter = Router();

subscriptionsRouter.post('/checkout', requireAuth, asyncHandler(startCheckout));
subscriptionsRouter.post('/mock-trial', requireAuth, asyncHandler(startMockTrial));
subscriptionsRouter.get('/me', requireAuth, asyncHandler(getMySubscription));
subscriptionsRouter.get('/invoices', requireAuth, asyncHandler(listInvoices));
subscriptionsRouter.post('/cancel', requireAuth, asyncHandler(cancelSubscription));
