'use client';
import Link from 'next/link';
import { useApi } from '@/lib/client';
import { Card, PageHeader, Stat, State, money } from '@/components/ui';

interface Dashboard {
  totals: { workers: number; clients: number; activeSubscribers: number; mrr: number; bookings: number };
  attention: { pendingVerifications: number; openDisputes: number; trialsExpiring: number };
  bookingsByDay: { date: string; count: number }[];
  completionRate: { completedPct: number | null; cancelledPct: number | null };
  trends: { workers: number | null; bookings: number | null };
  recentActivity: { id: string; action: string; targetType: string | null; actor: string | null; createdAt: string }[];
}

const trendText = (t: number | null) => (t === null ? 'No prior month' : `${t >= 0 ? '+' : ''}${t}% vs last month`);

export default function DashboardPage() {
  const { data, error, loading } = useApi<Dashboard>('dashboard');
  if (!data) return <State loading={loading} error={error} />;
  const max = Math.max(1, ...data.bookingsByDay.map((d) => d.count));

  return (
    <>
      <PageHeader title="Dashboard" subtitle="Platform overview" />
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <Stat label="Workers" value={data.totals.workers} hint={trendText(data.trends.workers)} />
        <Stat label="Active subscribers" value={data.totals.activeSubscribers} />
        <Stat label="MRR" value={money(data.totals.mrr)} />
        <Stat label="Bookings" value={data.totals.bookings} hint={trendText(data.trends.bookings)} />
      </div>

      <div className="mt-4 grid gap-4 lg:grid-cols-3">
        <Link href="/verify"><Stat label="Pending verifications" value={data.attention.pendingVerifications} /></Link>
        <Link href="/disputes"><Stat label="Open disputes" value={data.attention.openDisputes} /></Link>
        <Stat label="Trials expiring in 7 days" value={data.attention.trialsExpiring} />
      </div>

      <div className="mt-4 grid gap-4 lg:grid-cols-3">
        <Card className="lg:col-span-2">
          <h2 className="mb-4 font-display text-sm font-bold">Bookings this week</h2>
          <div className="flex h-40 items-end gap-3">
            {data.bookingsByDay.map((d) => (
              <div key={d.date} className="flex h-full flex-1 flex-col items-center justify-end gap-1">
                <span className="text-xs text-muted">{d.count}</span>
                <div className="w-full max-w-[72px] rounded-t-lg bg-teal" style={{ height: `${(d.count / max) * 100}%`, minHeight: 4 }} />
                <span className="text-[10px] text-muted">{new Date(d.date + 'T00:00:00Z').toLocaleDateString('en-US', { weekday: 'short', timeZone: 'UTC' })}</span>
              </div>
            ))}
          </div>
        </Card>
        <Card>
          <h2 className="mb-4 font-display text-sm font-bold">Completed vs cancelled</h2>
          {data.completionRate.completedPct === null ? (
            <p className="text-sm text-muted">No finished bookings yet.</p>
          ) : (
            <>
              <div className="flex h-3 overflow-hidden rounded-full bg-slate-100">
                <div className="bg-emerald-500" style={{ width: `${data.completionRate.completedPct}%` }} />
                <div className="bg-red-400" style={{ width: `${data.completionRate.cancelledPct}%` }} />
              </div>
              <p className="mt-3 text-sm">
                <b>{data.completionRate.completedPct}%</b> completed · <b>{data.completionRate.cancelledPct}%</b> cancelled
              </p>
            </>
          )}
        </Card>
      </div>

      <Card className="mt-4">
        <h2 className="mb-3 font-display text-sm font-bold">Recent activity</h2>
        {data.recentActivity.length === 0 ? (
          <p className="text-sm text-muted">Nothing yet.</p>
        ) : (
          <ul className="divide-y divide-line">
            {data.recentActivity.map((a) => (
              <li key={a.id} className="flex justify-between py-2 text-sm">
                <span>
                  <b>{a.action}</b> {a.targetType && <span className="text-muted">· {a.targetType}</span>}
                </span>
                <span className="text-xs text-muted">
                  {a.actor ?? 'system'} · {new Date(a.createdAt).toLocaleString()}
                </span>
              </li>
            ))}
          </ul>
        )}
      </Card>
    </>
  );
}
