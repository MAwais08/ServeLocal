import { Router } from 'express';
import { asyncHandler } from '../middleware/asyncHandler';
import { signup, login, sendOtp, verifyOtp, requestPasswordReset, confirmPasswordReset, verifyFirebaseTokenHandler, googleAuth, checkAvailability, firebaseLogin, completeProfile } from '../controllers/auth.controller';

export const authRouter = Router();

authRouter.post('/signup', asyncHandler(signup));
authRouter.post('/login', asyncHandler(login));
authRouter.post('/check-availability', asyncHandler(checkAvailability));
authRouter.post('/google', asyncHandler(googleAuth));
authRouter.post('/otp/send', asyncHandler(sendOtp));
authRouter.post('/send-otp', asyncHandler(sendOtp));
authRouter.post('/otp/verify', asyncHandler(verifyOtp));
authRouter.post('/verify-otp', asyncHandler(verifyOtp));
authRouter.post('/password-reset/request', asyncHandler(requestPasswordReset));
authRouter.post('/password-reset/confirm', asyncHandler(confirmPasswordReset));
authRouter.post('/verify-firebase-token', asyncHandler(verifyFirebaseTokenHandler));
authRouter.post('/firebase/login', asyncHandler(firebaseLogin));
authRouter.post('/firebase/complete-profile', asyncHandler(completeProfile));


