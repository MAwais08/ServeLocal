import { NextResponse } from 'next/server';
import { API_URL } from '@/lib/server';

// Step 1: password. The backend's step token is only good for step 2, so it is safe to hand to the browser.
export async function POST(req: Request) {
  const res = await fetch(`${API_URL}/api/admin/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: await req.text(),
    cache: 'no-store',
  });
  return NextResponse.json(await res.json().catch(() => ({})), { status: res.status });
}
