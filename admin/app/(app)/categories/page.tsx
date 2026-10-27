'use client';
import { FormEvent, useState } from 'react';
import { api, useApi } from '@/lib/client';
import { Badge, Button, Card, Input, PageHeader, State, Table, Td } from '@/components/ui';

interface Cat { id: string; name: string; group: string; icon: string; sortOrder: number; active: boolean; workerCount: number; jobCount: number }

export default function CategoriesPage() {
  const { data, error, loading, reload } = useApi<{ categories: Cat[] }>('categories');
  const [form, setForm] = useState({ name: '', group: '', icon: '' });
  const [actionError, setActionError] = useState<string | null>(null);

  async function run(fn: () => Promise<unknown>) {
    setActionError(null);
    try {
      await fn();
      await reload();
    } catch (e) {
      setActionError(e instanceof Error ? e.message : 'Action failed');
    }
  }

  function create(e: FormEvent) {
    e.preventDefault();
    void run(async () => {
      await api('categories', { method: 'POST', body: form });
      setForm({ name: '', group: '', icon: '' });
    });
  }

  return (
    <>
      <PageHeader title="Categories" subtitle="Hiding a category removes it from browsing; existing workers keep it" />
      {actionError && <div className="mb-3 rounded-xl bg-red-50 p-3 text-sm text-red-700">{actionError}</div>}
      <Card className="mb-4">
        <form onSubmit={create} className="flex flex-wrap gap-2">
          <Input required minLength={2} placeholder="Name" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} className="max-w-[200px]" />
          <Input required minLength={2} placeholder="Group (e.g. Home repair)" value={form.group} onChange={(e) => setForm({ ...form, group: e.target.value })} className="max-w-[240px]" />
          <Input required placeholder="Icon (emoji)" value={form.icon} onChange={(e) => setForm({ ...form, icon: e.target.value })} className="max-w-[120px]" />
          <Button type="submit">Add category</Button>
        </form>
      </Card>
      <Card>
        {!data ? (
          <State loading={loading} error={error} />
        ) : (
          <Table head={['', 'Name', 'Group', 'Workers', 'Jobs', 'Status', '']}>
            {data.categories.map((c) => (
              <tr key={c.id}>
                <Td className="text-xl">{c.icon}</Td>
                <Td className="font-semibold">{c.name}</Td>
                <Td>{c.group}</Td>
                <Td>{c.workerCount}</Td>
                <Td>{c.jobCount}</Td>
                <Td>{c.active ? <Badge tone="green">Visible</Badge> : <Badge>Hidden</Badge>}</Td>
                <Td className="text-right">
                  <Button variant="ghost" onClick={() => run(() => api(`categories/${c.id}/${c.active ? 'hide' : 'show'}`, { method: 'POST' }))}>
                    {c.active ? 'Hide' : 'Show'}
                  </Button>
                </Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
    </>
  );
}
