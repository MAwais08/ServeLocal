import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { acceptOffer, declineOffer } from '../controllers/jobOffers.controller';
import { proposeAppointment } from '../controllers/appointments.controller';

export const offersRouter = Router();

offersRouter.post('/:id/accept', requireAuth, asyncHandler(acceptOffer));
offersRouter.post('/:id/decline', requireAuth, asyncHandler(declineOffer));
offersRouter.post('/:id/appointment', requireAuth, asyncHandler(proposeAppointment));
