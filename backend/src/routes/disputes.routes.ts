import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { createDispute, listMyDisputes } from '../controllers/disputes.controller';

export const disputesRouter = Router();

disputesRouter.post('/', requireAuth, asyncHandler(createDispute));
disputesRouter.get('/mine', requireAuth, asyncHandler(listMyDisputes));
