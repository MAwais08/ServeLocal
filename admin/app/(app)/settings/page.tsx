'use client';
import { useState } from 'react';
import { api, useApi } from '@/lib/client';
import { Badge, Button, Card, PageHeader, State, Table, Td, date } from '@/components/ui';

interface Member { id: string; email: string; role: 'SUPER_ADMIN' | 'MODERATOR'; active: boolean; lastLoginAt: string | null }

export default function SettingsPage() {
  const me = useApi<{ id: string; role: string }>('me');
  const team = useApi<{ admins: Member[] }>('team');
  const [actionError, setActionError] = useState<string | null>(null);
  const isSuper = me.data?.role === 'SUPER_ADMIN';

  async function toggle(m: Member) {
    if (m.active && !window.confirm(`Deactivate ${m.email}? They lose access immediately.`)) return;
    setActionError(null);
    try {
      await api(`team/${m.id}`, { method: 'PATCH', body: { active: !m.active } });
      await team.reload();
    } catch (e) {
      setActionError(e instanceof Error ? e.message : 'Action failed');
    }
  }

  return (
    <>
      <PageHeader title="Settings" subtitle="Platform configuration and team access" />
      <Card className="mb-4">
        <h2 className="mb-3 font-display text-sm font-bold">Platform</h2>
        <dl className="grid gap-3 text-sm sm:grid-cols-2">
          <div><dt className="text-xs font-semibold uppercase text-muted">Worker subscription</dt><dd>$5.00 / month</dd></div>
          <div><dt className="text-xs font-semibold uppercase text-muted">Free trial</dt><dd>30 days, first subscription only</dd></div>
        </dl>
        <p className="mt-3 text-xs text-muted">Price and trial length are set in Stripe and the backend, so they are shown here but not editable.</p>
      </Card>

      <Card>
        <h2 className="mb-3 font-display text-sm font-bold">Team</h2>
        {actionError && <div className="mb-3 rounded-xl bg-red-50 p-3 text-sm text-red-700">{actionError}</div>}
        {!team.data ? (
          <State loading={team.loading} error={team.error} />
        ) : (
          <Table head={['Email', 'Role', 'Last sign-in', 'Status', '']}>
            {team.data.admins.map((m) => (
              <tr key={m.id}>
                <Td className="font-semibold">{m.email}</Td>
                <Td>{m.role === 'SUPER_ADMIN' ? 'Super admin' : 'Moderator'}</Td>
                <Td>{date(m.lastLoginAt)}</Td>
                <Td>{m.active ? <Badge tone="green">Active</Badge> : <Badge tone="red">Deactivated</Badge>}</Td>
                <Td className="text-right">
                  {isSuper && m.id !== me.data?.id && (
                    <Button variant={m.active ? 'danger' : 'ghost'} onClick={() => toggle(m)}>{m.active ? 'Deactivate' : 'Activate'}</Button>
                  )}
                </Td>
              </tr>
            ))}
          </Table>
        )}
        <p className="mt-3 text-xs text-muted">New admins are created on the server with <code>scripts/create-admin.ts</code>, which prints their authenticator setup link.</p>
      </Card>
    </>
  );
}
