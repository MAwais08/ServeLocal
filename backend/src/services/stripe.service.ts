import Stripe from 'stripe';
import { env } from '../config/env';

function getClient(): Stripe {
  return new Stripe(env.stripeSecretKey);
}

export async function createCustomer(email: string, userId: string): Promise<string> {
  const customer = await getClient().customers.create({ email, metadata: { userId } });
  return customer.id;
}

export async function createCheckoutSession(customerId: string, userId: string): Promise<string> {
  const session = await getClient().checkout.sessions.create({
    mode: 'subscription',
    customer: customerId,
    client_reference_id: userId,
    line_items: [{ price: env.stripePriceId, quantity: 1 }],
    subscription_data: { trial_period_days: 30 },
    success_url: env.stripeSuccessUrl,
    cancel_url: env.stripeCancelUrl,
  });

  if (!session.url) {
    throw new Error('Stripe did not return a checkout URL');
  }

  return session.url;
}

export function constructWebhookEvent(rawBody: Buffer, signature: string): Stripe.Event {
  return getClient().webhooks.constructEvent(rawBody, signature, env.stripeWebhookSecret);
}

export async function cancelAtPeriodEnd(subscriptionId: string): Promise<Stripe.Subscription> {
  return getClient().subscriptions.update(subscriptionId, { cancel_at_period_end: true });
}
