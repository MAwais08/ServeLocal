// Server-only helpers shared by the route handlers.
export const COOKIE = 'sl_admin';
export const API_URL = process.env.API_URL ?? 'http://localhost:5000';
export const SESSION_SECONDS = 8 * 60 * 60; // matches the backend's admin token lifetime

export const cookieOptions = {
  httpOnly: true,
  sameSite: 'strict' as const,
  secure: process.env.NODE_ENV === 'production',
  path: '/',
  maxAge: SESSION_SECONDS,
};
