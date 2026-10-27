import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  listNotifications,
  markNotificationRead,
  markAllNotificationsRead,
  registerDevice,
  unregisterDevice,
} from '../controllers/notifications.controller';

export const notificationsRouter = Router();

notificationsRouter.get('/', requireAuth, asyncHandler(listNotifications));
notificationsRouter.post('/read-all', requireAuth, asyncHandler(markAllNotificationsRead));
notificationsRouter.post('/:id/read', requireAuth, asyncHandler(markNotificationRead));

export const devicesRouter = Router();

devicesRouter.post('/', requireAuth, asyncHandler(registerDevice));
devicesRouter.delete('/', requireAuth, asyncHandler(unregisterDevice));
