import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { confirmAppointment } from '../controllers/appointments.controller';

export const appointmentsRouter = Router();

appointmentsRouter.post('/:id/confirm', requireAuth, asyncHandler(confirmAppointment));
