import { NextRequest, NextResponse } from 'next/server';

// Cheap gate: no cookie means no page. The backend still verifies the token on every call.
export function middleware(req: NextRequest) {
  const signedIn = req.cookies.has('sl_admin');
  const onLogin = req.nextUrl.pathname === '/login';
  if (!signedIn && !onLogin) return NextResponse.redirect(new URL('/login', req.url));
  if (signedIn && onLogin) return NextResponse.redirect(new URL('/dashboard', req.url));
  return NextResponse.next();
}

export const config = { matcher: ['/((?!api|_next|favicon.ico).*)'] };
