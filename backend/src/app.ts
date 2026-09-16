import express, { Express, NextFunction, Request, Response } from 'express';
import cors from 'cors';
import { authRouter } from './routes/auth.routes';
import { usersRouter } from './routes/users.routes';
import { workersRouter } from './routes/workers.routes';
import { categoriesRouter } from './routes/categories.routes';
import { bookingsRouter } from './routes/bookings.routes';
import { favouritesRouter } from './routes/favourites.routes';
import { subscriptionsRouter } from './routes/subscriptions.routes';
import { handleWebhook } from './controllers/subscriptions.controller';
import { adminRouter } from './routes/admin.routes';
import { chatRouter } from './routes/chat.routes';
import { jobPostsRouter } from './routes/jobPosts.routes';
import { offersRouter } from './routes/offers.routes';
import { appointmentsRouter } from './routes/appointments.routes';
import { gigsRouter } from './routes/gigs.routes';
import { clientsRouter } from './routes/clients.routes';
import { addressesRouter } from './routes/addresses.routes';
import { quotesRouter } from './routes/quotes.routes';
import { asyncHandler } from './middleware/asyncHandler';

export function createApp(): Express {
  const app = express();

  app.use(cors());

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

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  app.get('/api/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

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
  app.use('/api/conversations', chatRouter);
  app.use('/api/job-posts', jobPostsRouter);
  app.use('/api/offers', offersRouter);
  app.use('/api/appointments', appointmentsRouter);
  app.use('/api/gigs', gigsRouter);
  app.use('/api/quotes', quotesRouter);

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
    console.error(err);
    if (res.headersSent) {
      return;
    }
    res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}
