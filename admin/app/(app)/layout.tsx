'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { ReactNode } from 'react';
import { useApi } from '@/lib/client';

const NAV = [
  { group: 'Platform', items: [
    { href: '/dashboard', label: 'Dashboard' },
    { href: '/verify', label: 'Worker Verify' },
    { href: '/users', label: 'User Management' },
    { href: '/disputes', label: 'Disputes' },
    { href: '/revenue', label: 'Revenue' },
  ] },
  { group: 'Manage', items: [
    { href: '/categories', label: 'Categories' },
    { href: '/settings', label: 'Settings' },
  ] },
];

export default function AppLayout({ children }: { children: ReactNode }) {
  const path = usePathname();
  const { data: me } = useApi<{ email: string; role: string }>('me');

  async function signOut() {
    await fetch('/api/auth/logout', { method: 'POST' });
    window.location.href = '/login';
  }

  return (
    <div className="flex min-h-screen">
      <aside className="sticky top-0 flex h-screen w-60 shrink-0 flex-col bg-night p-4 text-white">
        <div className="mb-8 flex items-center gap-3 px-2">
          <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-teal">⌂</div>
          <div>
            <div className="font-display text-sm font-bold">ServLocal</div>
            <div className="text-[10px] uppercase tracking-widest text-white/50">Admin panel</div>
          </div>
        </div>
        <nav className="flex-1 space-y-6">
          {NAV.map((g) => (
            <div key={g.group}>
              <div className="mb-2 px-2 text-[10px] font-semibold uppercase tracking-widest text-white/40">{g.group}</div>
              {g.items.map((i) => (
                <Link
                  key={i.href}
                  href={i.href}
                  className={`mb-1 block rounded-xl px-3 py-2 text-sm font-semibold ${path.startsWith(i.href) ? 'bg-teal text-white' : 'text-white/70 hover:bg-white/10'}`}
                >
                  {i.label}
                </Link>
              ))}
            </div>
          ))}
        </nav>
        <div className="rounded-xl bg-white/5 p-3 text-xs">
          <div className="truncate font-semibold">{me?.email ?? '…'}</div>
          <div className="text-white/50">{me?.role === 'SUPER_ADMIN' ? 'Super admin' : 'Moderator'}</div>
          <button onClick={signOut} className="mt-2 text-teal-200 underline">
            Sign out
          </button>
        </div>
      </aside>
      <main className="min-w-0 flex-1 p-8">{children}</main>
    </div>
  );
}
