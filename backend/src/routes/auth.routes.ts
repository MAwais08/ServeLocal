import { Router } from 'express';
import { asyncHandler } from '../middleware/asyncHandler';
import { signup, login, sendOtp, verifyOtp, requestPasswordReset, confirmPasswordReset } from '../controllers/auth.controller';

export const authRouter = Router();

authRouter.post('/signup', asyncHandler(signup));
authRouter.post('/login', asyncHandler(login));
authRouter.post('/otp/send', asyncHandler(sendOtp));
authRouter.post('/otp/verify', asyncHandler(verifyOtp));
authRouter.post('/password-reset/request', asyncHandler(requestPasswordReset));
authRouter.post('/password-reset/confirm', asyncHandler(confirmPasswordReset));
