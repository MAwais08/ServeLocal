'use client';
import { FormEvent, useState } from 'react';
import { Button, Input } from '@/components/ui';

export default function LoginPage() {
  const [step, setStep] = useState<'password' | 'code'>('password');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [code, setCode] = useState('');
  const [stepToken, setStepToken] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function post(path: string, body: unknown) {
    const res = await fetch(path, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.error ?? 'Sign in failed');
    return data;
  }

  async function submit(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      if (step === 'password') {
        const data = await post('/api/auth/login', { email, password });
        setStepToken(data.stepToken);
        setStep('code');
      } else {
        await post('/api/auth/verify', { stepToken, code });
        window.location.href = '/dashboard';
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Sign in failed');
      if (step === 'code') setCode('');
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="flex min-h-screen items-center justify-center bg-night p-4">
      <form onSubmit={submit} className="w-full max-w-sm rounded-3xl bg-white p-8 shadow-2xl">
        <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-2xl bg-teal text-xl text-white">⌂</div>
        <h1 className="text-center font-display text-lg font-bold">ServLocal Admin</h1>
        <p className="mb-6 text-center text-xs text-muted">Internal operations console</p>

        {step === 'password' ? (
          <div className="space-y-3">
            <label className="block text-xs font-semibold text-muted">
              Email
              <Input type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} className="mt-1" />
            </label>
            <label className="block text-xs font-semibold text-muted">
              Password
              <Input type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} className="mt-1" />
            </label>
          </div>
        ) : (
          <label className="block text-center text-xs font-semibold text-muted">
            Enter the 6-digit code from your authenticator app
            <Input
              inputMode="numeric"
              autoComplete="one-time-code"
              autoFocus
              required
              maxLength={6}
              pattern="\d{6}"
              value={code}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))}
              className="mt-3 text-center font-display text-2xl tracking-[0.4em]"
            />
          </label>
        )}

        {error && <p className="mt-3 rounded-lg bg-red-50 p-2 text-center text-xs text-red-700">{error}</p>}

        <Button type="submit" disabled={busy} className="mt-5 w-full py-3">
          {busy ? 'Please wait…' : step === 'password' ? 'Continue' : 'Verify & Sign In'}
        </Button>
        {step === 'code' && (
          <button
            type="button"
            onClick={() => {
              setStep('password');
              setCode('');
              setError(null);
            }}
            className="mt-3 w-full text-xs text-muted"
          >
            ← Back to sign in
          </button>
        )}
      </form>
    </main>
  );
}
