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

  const rows = (tab === 'workers' ? data?.workers : data?.clients) ?? [];

  async function toggle(r: Row) {
    const reason = r.suspended ? undefined : window.prompt('Reason for suspension (optional)') ?? undefined;
    if (!r.suspended && reason === undefined) return;
    setActionError(null);
    try {
      await api(`users/${r.id}/${r.suspended ? 'unsuspend' : 'suspend'}`, { method: 'POST', body: { reason } });
      await reload();
    } catch (e) {
      setActionError(e instanceof Error ? e.message : 'Action failed');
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
    </>
  );
}
