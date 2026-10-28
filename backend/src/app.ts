import express, { Express, NextFunction, Request, Response } from 'express';
import cors from 'cors';
import rateLimit from 'express-rate-limit';
import { env } from './config/env';
import { authRouter } from './routes/auth.routes';
import { usersRouter } from './routes/users.routes';
import { workersRouter } from './routes/workers.routes';
import { categoriesRouter } from './routes/categories.routes';
import { bookingsRouter } from './routes/bookings.routes';
import { favouritesRouter } from './routes/favourites.routes';
import { subscriptionsRouter } from './routes/subscriptions.routes';
import { handleWebhook } from './controllers/subscriptions.controller';
import { adminRouter } from './routes/admin.routes';
import { disputesRouter } from './routes/disputes.routes';
import { chatRouter } from './routes/chat.routes';
import { jobPostsRouter } from './routes/jobPosts.routes';
import { offersRouter } from './routes/offers.routes';
import { appointmentsRouter } from './routes/appointments.routes';
import { gigsRouter } from './routes/gigs.routes';
import { clientsRouter } from './routes/clients.routes';
import { addressesRouter } from './routes/addresses.routes';
import { quotesRouter } from './routes/quotes.routes';
import { notificationsRouter, devicesRouter } from './routes/notifications.routes';
import { asyncHandler } from './middleware/asyncHandler';

export function createApp(): Express {
  const app = express();
  app.disable('x-powered-by');

  // Production: only the listed admin origins. Dev/test: open.
  app.use(cors(env.nodeEnv === 'production' ? { origin: env.corsOrigins } : undefined));

  // Stripe requires the raw, unparsed request body to verify the webhook
  // signature -- this route must be registered before express.json() so
  // req.body arrives as a Buffer, not a parsed object.
  app.post(
    '/api/subscriptions/webhook',
    express.raw({ type: 'application/json' }),
    asyncHandler(handleWebhook)
  );

  app.use(express.json());

  app.get('/', (_req, res) => {
    res.status(200).json({ status: 'ok', message: 'ServLocal API is live!' });
  });

  // Where Stripe Checkout / Billing Portal send the worker back (STRIPE_SUCCESS_URL /
  // STRIPE_CANCEL_URL point here). The app re-reads the subscription when it resumes.
  app.get('/billing/return', (_req, res) => {
    res
      .status(200)
      .type('html')
      .send(
        '<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">' +
          '<title>ServLocal</title><body style="font-family:sans-serif;text-align:center;padding:48px 24px">' +
          '<h2>All set</h2><p>You can close this page and return to the ServLocal app.</p></body>'
      );
  });

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  app.get('/api/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  // Brute-force / OTP-spam guard. Off outside production so the test suite's
  // many signups from one IP are not throttled.
  // shortcut: per-process counters — fine for one instance, share via Redis when scaling out.
  if (env.nodeEnv === 'production') {
    app.set('trust proxy', 1);
    app.use('/api/auth', rateLimit({ windowMs: 15 * 60 * 1000, limit: 30, standardHeaders: true, legacyHeaders: false }));
  }
  app.use('/api/auth', authRouter);
  app.use('/api/users', usersRouter);
  app.use('/api/workers', workersRouter);
  app.use('/api/clients', clientsRouter);
  app.use('/api/addresses', addressesRouter);
  app.use('/api/categories', categoriesRouter);
  app.use('/api/bookings', bookingsRouter);
  app.use('/api/favourites', favouritesRouter);
  app.use('/api/subscriptions', subscriptionsRouter);
  app.use('/api/admin', adminRouter);
  app.use('/api/disputes', disputesRouter);
  app.use('/api/conversations', chatRouter);
  app.use('/api/job-posts', jobPostsRouter);
  app.use('/api/offers', offersRouter);
  app.use('/api/appointments', appointmentsRouter);
  app.use('/api/gigs', gigsRouter);
  app.use('/api/quotes', quotesRouter);
  app.use('/api/notifications', notificationsRouter);
  app.use('/api/devices', devicesRouter);

  // Terminal error handler -- must be registered last, with all four
  // parameters, so Express recognizes it as error-handling middleware.
  // Without this, a rejected promise forwarded via asyncHandler's next(err)
  // would have nowhere to go and the request would hang.
  app.use((err: any, _req: Request, res: Response, _next: NextFunction) => {
    if (err?.code === 'ECONNABORTED' || err?.type === 'request.aborted') {
      if (!res.headersSent) {
        res.status(400).json({ error: 'Request aborted by client' });
      }
      return;
    }
    // Malformed JSON, oversized bodies etc. are the client's fault, not a server error.
    const clientStatus = err?.status ?? err?.statusCode;
    if (typeof clientStatus === 'number' && clientStatus >= 400 && clientStatus < 500) {
      if (!res.headersSent) {
        res.status(clientStatus).json({ error: clientStatus === 413 ? 'Request body too large' : 'Invalid request' });
      }
      return;
    }
    console.error(err);
    if (res.headersSent) {
      return;
    }
    res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}
