'use client';
import { FormEvent, useState } from 'react';
import { api, useApi } from '@/lib/client';
import { Badge, Button, Card, Input, PageHeader, State, Table, Td } from '@/components/ui';

interface Cat { id: string; name: string; group: string; icon: string; sortOrder: number; active: boolean; workerCount: number; jobCount: number }

export default function CategoriesPage() {
  const { data, error, loading, reload } = useApi<{ categories: Cat[] }>('categories');
  const [form, setForm] = useState({ name: '', group: '', icon: '' });
  const [actionError, setActionError] = useState<string | null>(null);
  const [editing, setEditing] = useState<{ id: string; name: string; group: string; icon: string } | null>(null);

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

  function saveEdit() {
    if (!editing) return;
    const { id, name, group, icon } = editing;
    void run(async () => {
      await api(`categories/${id}`, { method: 'PATCH', body: { name, group, icon } });
      setEditing(null);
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
                <Td className="text-xl">
                  {editing?.id === c.id ? <Input value={editing.icon} onChange={(e) => setEditing({ ...editing, icon: e.target.value })} className="w-16" /> : c.icon}
                </Td>
                <Td className="font-semibold">
                  {editing?.id === c.id ? <Input value={editing.name} onChange={(e) => setEditing({ ...editing, name: e.target.value })} /> : c.name}
                </Td>
                <Td>
                  {editing?.id === c.id ? <Input value={editing.group} onChange={(e) => setEditing({ ...editing, group: e.target.value })} /> : c.group}
                </Td>
                <Td>{c.workerCount}</Td>
                <Td>{c.jobCount}</Td>
                <Td>{c.active ? <Badge tone="green">Visible</Badge> : <Badge>Hidden</Badge>}</Td>
                <Td className="space-x-2 whitespace-nowrap text-right">
                  {editing?.id === c.id ? (
                    <>
                      <Button onClick={saveEdit}>Save</Button>
                      <Button variant="ghost" onClick={() => setEditing(null)}>Cancel</Button>
                    </>
                  ) : (
                    <>
                      <Button variant="ghost" onClick={() => setEditing({ id: c.id, name: c.name, group: c.group, icon: c.icon })}>Edit</Button>
                      <Button variant="ghost" onClick={() => run(() => api(`categories/${c.id}/${c.active ? 'hide' : 'show'}`, { method: 'POST' }))}>
                        {c.active ? 'Hide' : 'Show'}
                      </Button>
                    </>
                  )}
                </Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
    </>
  );
}
