import { NextResponse } from 'next/server';
import { API_URL, COOKIE, cookieOptions } from '@/lib/server';

// Step 2: 2FA code. The session token goes straight into an httpOnly cookie and never reaches page JS.
export async function POST(req: Request) {
  const res = await fetch(`${API_URL}/api/admin/auth/verify-2fa`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: await req.text(),
    cache: 'no-store',
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) return NextResponse.json({ error: data.error ?? 'Sign in failed' }, { status: res.status });

  const out = NextResponse.json({ admin: data.admin });
  out.cookies.set(COOKIE, data.token, cookieOptions);
  return out;
}
