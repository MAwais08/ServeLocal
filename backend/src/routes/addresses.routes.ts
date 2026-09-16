import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  listAddresses,
  createAddress,
  updateAddress,
  deleteAddress,
  setDefaultAddress,
} from '../controllers/addresses.controller';

export const addressesRouter = Router();

addressesRouter.get('/', requireAuth, asyncHandler(listAddresses));
addressesRouter.post('/', requireAuth, asyncHandler(createAddress));
addressesRouter.patch('/:id', requireAuth, asyncHandler(updateAddress));
addressesRouter.delete('/:id', requireAuth, asyncHandler(deleteAddress));
addressesRouter.post('/:id/default', requireAuth, asyncHandler(setDefaultAddress));
