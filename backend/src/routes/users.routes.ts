import { Router } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { getCurrentUser, uploadAvatar, updateCurrentUser } from '../controllers/users.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

export const usersRouter = Router();

usersRouter.get('/me', requireAuth, asyncHandler(getCurrentUser));
usersRouter.patch('/me', requireAuth, asyncHandler(updateCurrentUser));
usersRouter.post('/me/avatar', requireAuth, upload.single('file'), asyncHandler(uploadAvatar));
