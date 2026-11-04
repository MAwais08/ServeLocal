'use client';
import { useState } from 'react';
import { api, useApi } from '@/lib/client';
import { Badge, Button, Card, Input, PageHeader, State, Table, Tabs, Td, date } from '@/components/ui';

interface Row {
  id: string;
  email: string;
  fullName: string;
  createdAt: string;
  suspended: boolean;
  jobCount?: number;
  bookingCount?: number;
  workerProfile?: { trade: string; subscriptionStatus: string };
}
type Tab = 'workers' | 'clients';

export default function UsersPage() {
  const [tab, setTab] = useState<Tab>('workers');
  const [search, setSearch] = useState('');
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(1);
  const path = `users/${tab}?page=${page}${query ? `&search=${encodeURIComponent(query)}` : ''}`;
  const { data, error, loading, reload } = useApi<{ workers?: Row[]; clients?: Row[] }>(path);
  const [actionError, setActionError] = useState<string | null>(null);
  const [suspending, setSuspending] = useState<Row | null>(null);
  const [reason, setReason] = useState('');

  const rows = (tab === 'workers' ? data?.workers : data?.clients) ?? [];

  async function send(r: Row, why?: string) {
    setActionError(null);
    try {
      await api(`users/${r.id}/${r.suspended ? 'unsuspend' : 'suspend'}`, { method: 'POST', body: { reason: why } });
      await reload();
    } catch (e) {
      setActionError(e instanceof Error ? e.message : 'Action failed');
    }
  }

  function toggle(r: Row) {
    if (r.suspended) {
      void send(r);
    } else {
      setReason('');
      setSuspending(r);
    }
  }

  return (
    <>
      <PageHeader title="User Management" subtitle="Workers and clients" />
      <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
        <Tabs
          value={tab}
          onChange={(t) => {
            setTab(t);
            setPage(1);
          }}
          tabs={[
            { id: 'workers', label: 'Workers' },
            { id: 'clients', label: 'Clients' },
          ]}
        />
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setPage(1);
            setQuery(search.trim());
          }}
          className="flex gap-2"
        >
          <Input placeholder="Search name or email" value={search} onChange={(e) => setSearch(e.target.value)} />
          <Button type="submit" variant="ghost">Search</Button>
        </form>
      </div>
      {actionError && <div className="mb-3 rounded-xl bg-red-50 p-3 text-sm text-red-700">{actionError}</div>}
      <Card>
        {!data ? (
          <State loading={loading} error={error} />
        ) : (
          <Table head={tab === 'workers' ? ['Name', 'Trade', 'Plan', 'Jobs', 'Joined', 'Status', ''] : ['Name', 'Bookings', 'Joined', 'Status', '']}>
            {rows.map((r) => (
              <tr key={r.id}>
                <Td>
                  <div className="font-semibold">{r.fullName}</div>
                  <div className="text-xs text-muted">{r.email}</div>
                </Td>
                {tab === 'workers' && <Td>{r.workerProfile?.trade}</Td>}
                {tab === 'workers' && <Td><Badge tone={r.workerProfile?.subscriptionStatus === 'ACTIVE' ? 'green' : r.workerProfile?.subscriptionStatus === 'TRIALING' ? 'blue' : 'gray'}>{r.workerProfile?.subscriptionStatus}</Badge></Td>}
                <Td>{r.jobCount ?? r.bookingCount ?? 0}</Td>
                <Td>{date(r.createdAt)}</Td>
                <Td>{r.suspended ? <Badge tone="red">Suspended</Badge> : <Badge tone="green">Active</Badge>}</Td>
                <Td className="text-right">
                  <Button variant={r.suspended ? 'ghost' : 'danger'} onClick={() => toggle(r)}>{r.suspended ? 'Unsuspend' : 'Suspend'}</Button>
                </Td>
              </tr>
            ))}
          </Table>
        )}
        <div className="mt-4 flex justify-end gap-2">
          <Button variant="ghost" disabled={page === 1} onClick={() => setPage(page - 1)}>Previous</Button>
          <Button variant="ghost" disabled={rows.length < 20} onClick={() => setPage(page + 1)}>Next</Button>
        </div>
      </Card>
      {suspending && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4" role="dialog" aria-modal="true">
          <div className="w-full max-w-md rounded-2xl bg-white p-5 shadow-card">
            <h2 className="font-display text-lg font-bold">Suspend {suspending.fullName}?</h2>
            <p className="mt-1 text-sm text-muted">They are blocked from signing in and hidden from search. Their open bookings are not touched.</p>
            <textarea
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="Reason (optional, kept in the audit log)"
              rows={3}
              className="mt-3 w-full rounded-xl border border-line p-3 text-sm outline-none focus:border-teal focus:ring-2 focus:ring-teal/20"
            />
            <div className="mt-4 flex justify-end gap-2">
              <Button variant="ghost" onClick={() => setSuspending(null)}>Cancel</Button>
              <Button
                variant="danger"
                onClick={() => {
                  const target = suspending;
                  setSuspending(null);
                  void send(target, reason.trim() || undefined);
                }}
              >
                Suspend
              </Button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
