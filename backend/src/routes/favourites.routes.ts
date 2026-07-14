import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { addFavourite, listFavourites, removeFavourite } from '../controllers/favourites.controller';

export const favouritesRouter = Router();

favouritesRouter.post('/', requireAuth, asyncHandler(addFavourite));
favouritesRouter.get('/', requireAuth, asyncHandler(listFavourites));
favouritesRouter.delete('/:workerId', requireAuth, asyncHandler(removeFavourite));
