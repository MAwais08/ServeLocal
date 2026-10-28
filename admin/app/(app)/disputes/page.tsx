'use client';
import { useState } from 'react';
import { api, useApi } from '@/lib/client';
import { Badge, Button, Card, Input, PageHeader, State, Table, Tabs, Td, Textarea, date, money } from '@/components/ui';

interface Row {
  id: string;
  label: string;
  issueType: string;
  priority: 'LOW' | 'MEDIUM' | 'HIGH';
  status: 'OPEN' | 'IN_REVIEW' | 'RESOLVED';
  createdAt: string;
  reporterRole: string;
  clientName: string | null;
  workerName: string | null;
}
interface Party { id: string; fullName: string; email: string; phone: string | null; suspended: boolean }
interface Detail extends Row {
  description: string;
  resolutionNote: string | null;
  booking: { scheduledAt: string; address: string; description: string; status: string; finalAmount: string | null; cashConfirmed: boolean };
  client: Party | null;
  worker: Party | null;
  notes: { id: string; body: string; createdAt: string }[];
  transcript: { id: string; senderId: string; content: string | null; imageUrl: string | null; createdAt: string }[];
}
type Tab = 'OPEN' | 'IN_REVIEW' | 'RESOLVED';

const tone = { HIGH: 'red', MEDIUM: 'amber', LOW: 'gray' } as const;

export default function DisputesPage() {
  const [tab, setTab] = useState<Tab>('OPEN');
  const [q, setQ] = useState('');
  const [openId, setOpenId] = useState<string | null>(null);
  const list = useApi<{ counts: Record<string, number>; disputes: Row[] }>(`disputes?status=${tab}${q ? `&q=${encodeURIComponent(q)}` : ''}`);

  return (
    <>
      <PageHeader title="Disputes" subtitle="Reports from clients and workers" />
      <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
        <Tabs
          value={tab}
          onChange={setTab}
          tabs={[
            { id: 'OPEN', label: 'Open', count: list.data?.counts.OPEN },
            { id: 'IN_REVIEW', label: 'In review', count: list.data?.counts.IN_REVIEW },
            { id: 'RESOLVED', label: 'Resolved', count: list.data?.counts.RESOLVED },
          ]}
        />
        <Input placeholder="Search D-001 or text" value={q} onChange={(e) => setQ(e.target.value)} className="max-w-xs" />
      </div>
      <Card>
        {!list.data ? (
          <State loading={list.loading} error={list.error} />
        ) : list.data.disputes.length === 0 ? (
          <p className="text-sm text-muted">No disputes.</p>
        ) : (
          <Table head={['#', 'Issue', 'Client', 'Worker', 'Priority', 'Opened', '']}>
            {list.data.disputes.map((d) => (
              <tr key={d.id}>
                <Td className="whitespace-nowrap font-semibold">{d.label}</Td>
                <Td>{d.issueType.replace('_', ' ')}</Td>
                <Td>{d.clientName}</Td>
                <Td>{d.workerName}</Td>
                <Td><Badge tone={tone[d.priority]}>{d.priority}</Badge></Td>
                <Td>{date(d.createdAt)}</Td>
                <Td className="text-right"><Button variant="ghost" onClick={() => setOpenId(d.id)}>Open</Button></Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
      {openId && <Drawer id={openId} onClose={() => setOpenId(null)} onChanged={list.reload} />}
    </>
  );
}

function Drawer({ id, onClose, onChanged }: { id: string; onClose: () => void; onChanged: () => void }) {
  const { data: d, error, loading, reload } = useApi<Detail>(`disputes/${id}`);
  const [note, setNote] = useState('');
  const [resolution, setResolution] = useState('');
  const [suspend, setSuspend] = useState<'' | 'CLIENT' | 'WORKER'>('');
  const [actionError, setActionError] = useState<string | null>(null);

  async function run(fn: () => Promise<unknown>) {
    setActionError(null);
    try {
      await fn();
      await reload();
      onChanged();
    } catch (e) {
      setActionError(e instanceof Error ? e.message : 'Action failed');
    }
  }
  const resolved = d?.status === 'RESOLVED';

  return (
    <div className="fixed inset-0 z-20 flex justify-end bg-black/40" onClick={onClose}>
      <div className="h-full w-full max-w-xl overflow-y-auto bg-canvas p-6" onClick={(e) => e.stopPropagation()}>
        <div className="mb-4 flex items-center justify-between">
          <h2 className="font-display text-lg font-bold">{d?.label ?? 'Dispute'}</h2>
          <Button variant="ghost" onClick={onClose}>Close</Button>
        </div>
        {!d ? (
          <State loading={loading} error={error} />
        ) : (
          <div className="space-y-4">
            {actionError && <div className="rounded-xl bg-red-50 p-3 text-sm text-red-700">{actionError}</div>}
            <Card>
              <div className="mb-2 flex gap-2"><Badge tone={tone[d.priority]}>{d.priority}</Badge><Badge tone="blue">{d.status}</Badge><Badge>{d.issueType.replace('_', ' ')}</Badge></div>
              <p className="text-sm">{d.description}</p>
              <p className="mt-2 text-xs text-muted">Reported by the {d.reporterRole.toLowerCase()} on {date(d.createdAt)}</p>
              {!resolved && (
                <div className="mt-3 flex flex-wrap gap-2">
                  <Button variant="ghost" onClick={() => run(() => api(`disputes/${id}`, { method: 'PATCH', body: { status: 'IN_REVIEW', assignToMe: true } }))}>Take it</Button>
                  {(['LOW', 'MEDIUM', 'HIGH'] as const).map((p) => (
                    <Button key={p} variant="ghost" disabled={d.priority === p} onClick={() => run(() => api(`disputes/${id}`, { method: 'PATCH', body: { priority: p } }))}>{p}</Button>
                  ))}
                </div>
              )}
            </Card>

            <Card>
              <h3 className="mb-2 text-sm font-bold">Booking</h3>
              <p className="text-sm">{d.booking.description}</p>
              <p className="text-xs text-muted">{d.booking.address} · {date(d.booking.scheduledAt)} · {d.booking.status}{d.booking.finalAmount ? ` · paid ${money(d.booking.finalAmount)} cash` : ''}</p>
              <div className="mt-3 grid grid-cols-2 gap-3 text-sm">
                {([['Client', d.client], ['Worker', d.worker]] as const).map(([label, p]) => (
                  <div key={label}>
                    <div className="text-xs font-semibold uppercase text-muted">{label}</div>
                    <div>{p?.fullName ?? 'Deleted'}</div>
                    <div className="text-xs text-muted">{p?.email}<br />{p?.phone}</div>
                    {p?.suspended && <Badge tone="red">Suspended</Badge>}
                  </div>
                ))}
              </div>
            </Card>

            <Card>
              <h3 className="mb-2 text-sm font-bold">Chat transcript (read-only)</h3>
              {d.transcript.length === 0 ? (
                <p className="text-sm text-muted">No messages between these two.</p>
              ) : (
                <div className="max-h-64 space-y-2 overflow-y-auto">
                  {d.transcript.map((m) => (
                    <div key={m.id} className={`max-w-[85%] rounded-xl px-3 py-2 text-sm ${m.senderId === d.client?.id ? 'bg-slate-100' : 'ml-auto bg-teal/10'}`}>
                      <div className="text-[10px] font-semibold uppercase text-muted">{m.senderId === d.client?.id ? 'Client' : 'Worker'}</div>
                      {m.content ?? (m.imageUrl ? <a className="text-teal underline" href={m.imageUrl} target="_blank" rel="noreferrer">[image]</a> : '[card]')}
                      <div className="text-[10px] text-muted">{new Date(m.createdAt).toLocaleString()}</div>
                    </div>
                  ))}
                </div>
              )}
            </Card>

            <Card>
              <h3 className="mb-2 text-sm font-bold">Internal notes</h3>
              {d.notes.map((n) => <p key={n.id} className="mb-2 rounded-lg bg-slate-50 p-2 text-sm">{n.body}<span className="block text-[10px] text-muted">{new Date(n.createdAt).toLocaleString()}</span></p>)}
              <Textarea rows={2} placeholder="Add a note (not shown to users)" value={note} onChange={(e) => setNote(e.target.value)} />
              <Button className="mt-2" variant="ghost" disabled={!note.trim()} onClick={() => run(async () => { await api(`disputes/${id}/notes`, { method: 'POST', body: { body: note } }); setNote(''); })}>Add note</Button>
            </Card>

            {resolved ? (
              <Card><h3 className="mb-1 text-sm font-bold">Resolution</h3><p className="text-sm">{d.resolutionNote}</p></Card>
            ) : (
              <Card>
                <h3 className="mb-2 text-sm font-bold">Resolve</h3>
                <Textarea rows={3} placeholder="What was decided? Both parties are notified with this text." value={resolution} onChange={(e) => setResolution(e.target.value)} />
                <select className="mt-2 w-full rounded-xl border border-line bg-white px-3 py-2 text-sm" value={suspend} onChange={(e) => setSuspend(e.target.value as '' | 'CLIENT' | 'WORKER')}>
                  <option value="">Do not suspend anyone</option>
                  <option value="CLIENT">Suspend the client</option>
                  <option value="WORKER">Suspend the worker</option>
                </select>
                <Button className="mt-3" disabled={resolution.trim().length < 5} onClick={() => run(() => api(`disputes/${id}/resolve`, { method: 'POST', body: { resolutionNote: resolution, ...(suspend ? { suspend } : {}) } }))}>Resolve dispute</Button>
              </Card>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
