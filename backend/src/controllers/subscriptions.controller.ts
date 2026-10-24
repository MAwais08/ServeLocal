import { Request, Response } from 'express';
import Stripe from 'stripe';
import { Prisma, SubscriptionStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import * as stripeService from '../services/stripe.service';

function mapStripeStatus(status: Stripe.Subscription.Status): SubscriptionStatus {
  switch (status) {
    case 'trialing':
      return 'TRIALING';
    case 'active':
      return 'ACTIVE';
    case 'past_due':
    case 'unpaid':
      return 'PAST_DUE';
    case 'canceled':
    case 'incomplete_expired':
      return 'CANCELED';
    default:
      return 'INACTIVE';
  }
}

export async function startCheckout(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (!worker) {
    res.status(404).json({ error: 'No worker account found for this user' });
    return;
  }

  let customerId = worker.stripeCustomerId;
  if (!customerId) {
    customerId = await stripeService.createCustomer(worker.email, userId);
    await prisma.worker.update({ where: { id: userId }, data: { stripeCustomerId: customerId } });
  }

  const checkoutUrl = await stripeService.createCheckoutSession(customerId, userId, !worker.stripeSubscriptionId);

  res.status(200).json({ checkoutUrl });
}

export async function openBillingPortal(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId }, select: { stripeCustomerId: true } });
  if (!worker?.stripeCustomerId) {
    res.status(409).json({ error: 'No billing account yet — start a subscription first' });
    return;
  }

  const portalUrl = await stripeService.createPortalSession(worker.stripeCustomerId);
  res.status(200).json({ portalUrl });
}

export async function handleWebhook(req: Request, res: Response): Promise<void> {
  const signature = req.headers['stripe-signature'];
  if (typeof signature !== 'string') {
    res.status(400).json({ error: 'Missing Stripe-Signature header' });
    return;
  }

  let event: Stripe.Event;
  try {
    event = stripeService.constructWebhookEvent(req.body, signature);
  } catch {
    res.status(400).json({ error: 'Invalid Stripe webhook signature' });
    return;
  }

  switch (event.type) {
    case 'checkout.session.completed': {
      const session = event.data.object as Stripe.Checkout.Session;
      const userId = session.client_reference_id;
      const subscriptionId =
        typeof session.subscription === 'string' ? session.subscription : session.subscription?.id;
      if (userId && subscriptionId) {
        await prisma.worker.updateMany({
          where: { id: userId },
          data: { stripeSubscriptionId: subscriptionId, subscriptionStatus: 'TRIALING' },
        });
      }
      break;
    }
    case 'customer.subscription.created':
    case 'customer.subscription.updated':
    case 'customer.subscription.deleted': {
      const subscription = event.data.object as Stripe.Subscription;
      await prisma.worker.updateMany({
        where: { stripeSubscriptionId: subscription.id },
        data: {
          subscriptionStatus: mapStripeStatus(subscription.status),
          currentPeriodEnd: new Date(subscription.current_period_end * 1000),
        },
      });
      break;
    }
    case 'invoice.paid':
    case 'invoice.payment_failed': {
      const invoice = event.data.object as Stripe.Invoice;
      const subscriptionId =
        typeof invoice.subscription === 'string' ? invoice.subscription : invoice.subscription?.id;
      if (subscriptionId) {
        const worker = await prisma.worker.findUnique({ where: { stripeSubscriptionId: subscriptionId } });
        if (worker) {
          const amountCents = event.type === 'invoice.paid' ? invoice.amount_paid : invoice.amount_due;
          try {
            await prisma.invoice.create({
              data: {
                workerId: worker.id,
                stripeInvoiceId: invoice.id,
                amount: amountCents / 100,
                status: event.type === 'invoice.paid' ? 'PAID' : 'OPEN',
              },
            });
          } catch (error) {
            if (!(error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002')) {
              throw error;
            }
          }
        }
      }
      break;
    }
    default:
      break;
  }

  res.status(200).json({ received: true });
}

export async function getMySubscription(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({
    where: { id: userId },
    select: { subscriptionStatus: true, currentPeriodEnd: true },
  });

  if (!worker) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  res.status(200).json(worker);
}

export async function listInvoices(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (!worker) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const invoices = await prisma.invoice.findMany({
    where: { workerId: worker.id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
  });

  res.status(200).json({ invoices, page, limit });
}

export async function cancelSubscription(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (!worker) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  if (!worker.stripeSubscriptionId) {
    res.status(409).json({ error: 'No active subscription to cancel' });
    return;
  }

  await stripeService.cancelAtPeriodEnd(worker.stripeSubscriptionId);

  res.status(200).json({ message: 'Subscription will be cancelled at the end of the current billing period' });
}

export async function startMockTrial(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  if (req.user?.role !== 'WORKER') {
    res.status(403).json({ error: 'Only workers have a subscription' });
    return;
  }

  const periodEnd = new Date();
  periodEnd.setDate(periodEnd.getDate() + 30);

  const updated = await prisma.worker.update({
    where: { id: userId },
    data: {
      subscriptionStatus: 'TRIALING',
      currentPeriodEnd: periodEnd,
    },
  });

  res.status(200).json({
    subscriptionStatus: updated.subscriptionStatus,
    currentPeriodEnd: updated.currentPeriodEnd,
  });
}
