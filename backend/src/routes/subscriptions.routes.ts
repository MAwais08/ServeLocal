import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { env } from '../config/env';
import {
  startCheckout,
  getMySubscription,
  listInvoices,
  cancelSubscription,
  startMockTrial,
  openBillingPortal,
} from '../controllers/subscriptions.controller';

export const subscriptionsRouter = Router();

subscriptionsRouter.post('/checkout', requireAuth, asyncHandler(startCheckout));
subscriptionsRouter.post('/portal', requireAuth, asyncHandler(openBillingPortal));
// Free-trial shortcut that skips Stripe — would let anyone extend a trial forever, so dev only.
if (env.enableDevShortcuts) {
  subscriptionsRouter.post('/mock-trial', requireAuth, asyncHandler(startMockTrial));
}
subscriptionsRouter.get('/me', requireAuth, asyncHandler(getMySubscription));
subscriptionsRouter.get('/invoices', requireAuth, asyncHandler(listInvoices));
subscriptionsRouter.post('/cancel', requireAuth, asyncHandler(cancelSubscription));
