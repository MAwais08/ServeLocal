import { Router, Request, Response, NextFunction } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { getCurrentUser, uploadAvatar, updateCurrentUser, changePassword, deleteCurrentUser } from '../controllers/users.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

const avatarUploadMiddleware = (req: Request, res: Response, next: NextFunction) => {
  upload.fields([{ name: 'file', maxCount: 1 }, { name: 'avatar', maxCount: 1 }])(req, res, (err) => {
    if (err) return next(err);
    const files = req.files as { [fieldname: string]: Express.Multer.File[] } | undefined;
    if (files) {
      if (files['file'] && files['file'].length > 0) {
        req.file = files['file'][0];
      } else if (files['avatar'] && files['avatar'].length > 0) {
        req.file = files['avatar'][0];
      }
    }
    next();
  });
};

export const usersRouter = Router();

usersRouter.get('/me', requireAuth, asyncHandler(getCurrentUser));
usersRouter.patch('/me', requireAuth, asyncHandler(updateCurrentUser));
usersRouter.delete('/me', requireAuth, asyncHandler(deleteCurrentUser));
usersRouter.post('/me/password', requireAuth, asyncHandler(changePassword));
usersRouter.post('/me/avatar', requireAuth, avatarUploadMiddleware, asyncHandler(uploadAvatar));
