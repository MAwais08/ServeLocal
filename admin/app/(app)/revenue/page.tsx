'use client';
import { useApi } from '@/lib/client';
import { Badge, Card, PageHeader, Stat, State, Table, Td, date, money } from '@/components/ui';

interface Summary {
  mrr: number;
  activeSubscribers: number;
  trialingSubscribers: number;
  pastDueSubscribers: number;
  cancelledSubscribers: number;
  arpu: number;
  trialsExpiringThisWeek: number;
}
interface Tx { id: string; amount: string; status: string; createdAt: string; workerProfile: { trade: string; user: { fullName: string } } }

export default function RevenuePage() {
  const summary = useApi<Summary>('revenue/summary');
  const monthly = useApi<{ months: { month: string; revenue: number }[] }>('revenue/monthly');
  const tx = useApi<{ transactions: Tx[] }>('revenue/transactions');

  const s = summary.data;
  const max = Math.max(1, ...(monthly.data?.months.map((m) => m.revenue) ?? [1]));

  return (
    <>
      <PageHeader title="Revenue" subtitle="Worker subscriptions only. ServLocal never touches job payments." />
      {!s ? (
        <State loading={summary.loading} error={summary.error} />
      ) : (
        <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          <Stat label="MRR" value={money(s.mrr)} hint={`${s.activeSubscribers} paying × ${money(s.arpu)}`} />
          <Stat label="Trialing" value={s.trialingSubscribers} hint={`${s.trialsExpiringThisWeek} end within 7 days`} />
          <Stat label="Past due" value={s.pastDueSubscribers} />
          <Stat label="Cancelled" value={s.cancelledSubscribers} />
        </div>
      )}

      <Card className="mt-4">
        <h2 className="mb-4 font-display text-sm font-bold">Paid invoices by month</h2>
        {!monthly.data ? (
          <State loading={monthly.loading} error={monthly.error} />
        ) : monthly.data.months.length === 0 ? (
          <p className="text-sm text-muted">No paid invoices yet.</p>
        ) : (
          <div className="flex h-40 items-end gap-3">
            {monthly.data.months.map((m) => (
              <div key={m.month} className="flex h-full flex-1 flex-col items-center justify-end gap-1">
                <span className="text-xs text-muted">{money(m.revenue)}</span>
                <div className="w-full max-w-[72px] rounded-t-lg bg-teal" style={{ height: `${(m.revenue / max) * 100}%`, minHeight: 4 }} />
                <span className="text-[10px] text-muted">{m.month}</span>
              </div>
            ))}
          </div>
        )}
      </Card>

      <Card className="mt-4">
        <h2 className="mb-3 font-display text-sm font-bold">Recent transactions</h2>
        {!tx.data ? (
          <State loading={tx.loading} error={tx.error} />
        ) : (
          <Table head={['Worker', 'Trade', 'Amount', 'Status', 'Date']}>
            {tx.data.transactions.map((t) => (
              <tr key={t.id}>
                <Td>{t.workerProfile.user.fullName}</Td>
                <Td>{t.workerProfile.trade}</Td>
                <Td>{money(t.amount)}</Td>
                <Td><Badge tone={t.status === 'PAID' ? 'green' : t.status === 'OPEN' ? 'amber' : 'red'}>{t.status}</Badge></Td>
                <Td>{date(t.createdAt)}</Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
    </>
  );
}
