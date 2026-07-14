import { Router } from 'express';
import { asyncHandler } from '../middleware/asyncHandler';
import { listCategories } from '../controllers/categories.controller';

export const categoriesRouter = Router();

categoriesRouter.get('/', asyncHandler(listCategories));
