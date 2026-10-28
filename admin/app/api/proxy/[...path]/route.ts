import { NextRequest, NextResponse } from 'next/server';
import { API_URL, COOKIE } from '@/lib/server';

// Browser code calls /api/proxy/<backend path>; the token is added here from the httpOnly cookie.
async function forward(req: NextRequest, { params }: { params: { path: string[] } }) {
  const token = req.cookies.get(COOKIE)?.value;
  if (!token) return NextResponse.json({ error: 'Not signed in' }, { status: 401 });

  const target = new URL(`${API_URL}/api/admin/${params.path.join('/')}${req.nextUrl.search}`);
  // An encoded "../" must not climb out of the admin API.
  if (!target.pathname.startsWith('/api/admin/')) return NextResponse.json({ error: 'Not found' }, { status: 404 });
  const url = target.toString();
  const hasBody = req.method !== 'GET' && req.method !== 'HEAD';
  const res = await fetch(url, {
    method: req.method,
    headers: {
      Authorization: `Bearer ${token}`,
      ...(hasBody ? { 'Content-Type': 'application/json' } : {}),
    },
    body: hasBody ? await req.text() : undefined,
    cache: 'no-store',
  });
  const out = NextResponse.json(await res.json().catch(() => ({})), { status: res.status });
  if (res.status === 401) out.cookies.delete(COOKIE); // token expired or admin revoked
  return out;
}

export const GET = forward;
export const POST = forward;
export const PATCH = forward;
export const PUT = forward;
export const DELETE = forward;
