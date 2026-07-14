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
      return 'CANCELLED';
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

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  let customerId = profile.stripeCustomerId;
  if (!customerId) {
    const user = await prisma.user.findUniqueOrThrow({ where: { id: userId } });
    customerId = await stripeService.createCustomer(user.email, userId);
    await prisma.workerProfile.update({ where: { userId }, data: { stripeCustomerId: customerId } });
  }

  const checkoutUrl = await stripeService.createCheckoutSession(customerId, userId);

  res.status(200).json({ checkoutUrl });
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
        await prisma.workerProfile.updateMany({
          where: { userId },
          data: { stripeSubscriptionId: subscriptionId, subscriptionStatus: 'TRIALING' },
        });
      }
      break;
    }
    case 'customer.subscription.updated':
    case 'customer.subscription.deleted': {
      const subscription = event.data.object as Stripe.Subscription;
      await prisma.workerProfile.updateMany({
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
        const profile = await prisma.workerProfile.findUnique({ where: { stripeSubscriptionId: subscriptionId } });
        if (profile) {
          const amountCents = event.type === 'invoice.paid' ? invoice.amount_paid : invoice.amount_due;
          try {
            await prisma.invoice.create({
              data: {
                workerProfileId: profile.id,
                stripeInvoiceId: invoice.id,
                amount: amountCents / 100,
                status: event.type === 'invoice.paid' ? 'PAID' : 'FAILED',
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

  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: { subscriptionStatus: true, currentPeriodEnd: true },
  });

  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  res.status(200).json(profile);
}

export async function listInvoices(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const invoices = await prisma.invoice.findMany({
    where: { workerProfileId: profile.id },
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

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  if (!profile.stripeSubscriptionId) {
    res.status(409).json({ error: 'No active subscription to cancel' });
    return;
  }

  await stripeService.cancelAtPeriodEnd(profile.stripeSubscriptionId);

  res.status(200).json({ message: 'Subscription will be cancelled at the end of the current billing period' });
}
