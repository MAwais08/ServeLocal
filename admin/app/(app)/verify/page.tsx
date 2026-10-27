'use client';
import { useState } from 'react';
import { api, useApi } from '@/lib/client';
import { Badge, Button, Card, PageHeader, State, Tabs, Textarea, date } from '@/components/ui';

interface W {
  userId: string;
  trade: string;
  verificationStatus: 'UNSUBMITTED' | 'PENDING' | 'APPROVED' | 'REJECTED';
  govIdUrl: string | null;
  insuranceDocUrl: string | null;
  createdAt: string;
  user: { fullName: string; email: string };
  category: { name: string };
}
type Tab = 'PENDING' | 'APPROVED' | 'REJECTED';

export default function VerifyPage() {
  const [tab, setTab] = useState<Tab>('PENDING');
  const { data, error, loading, reload } = useApi<{ workers: W[]; counts: Record<string, number> }>(`workers/verifications?status=${tab}`);
  const [rejecting, setRejecting] = useState<string | null>(null);
  const [reason, setReason] = useState('');
  const [actionError, setActionError] = useState<string | null>(null);

  async function act(id: string, kind: 'approve' | 'reject') {
    setActionError(null);
    try {
      await api(`workers/${id}/${kind}`, { method: 'POST', body: kind === 'reject' ? { reason } : {} });
      setRejecting(null);
      setReason('');
      await reload();
    } catch (e) {
      setActionError(e instanceof Error ? e.message : 'Action failed');
    }
  }

  return (
    <>
      <PageHeader title="Worker Verification" subtitle="Review identity and insurance documents" />
      <Tabs
        value={tab}
        onChange={setTab}
        tabs={(['PENDING', 'APPROVED', 'REJECTED'] as Tab[]).map((t) => ({ id: t, label: t[0] + t.slice(1).toLowerCase(), count: data?.counts[t] }))}
      />
      {actionError && <div className="mb-3 rounded-xl bg-red-50 p-3 text-sm text-red-700">{actionError}</div>}
      {!data ? (
        <State loading={loading} error={error} />
      ) : data.workers.length === 0 ? (
        <Card className="text-sm text-muted">Nothing here.</Card>
      ) : (
        <div className="space-y-3">
          {data.workers.map((w) => (
            <Card key={w.userId}>
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div>
                  <div className="font-display font-bold">{w.user.fullName}</div>
                  <div className="text-sm text-muted">
                    {w.user.email} · {w.trade} ({w.category.name}) · joined {date(w.createdAt)}
                  </div>
                  <div className="mt-2 flex gap-3 text-sm">
                    {/* Signed, time-limited links: the documents are private. */}
                    {w.govIdUrl ? <a className="text-teal underline" href={w.govIdUrl} target="_blank" rel="noreferrer">Government ID</a> : <span className="text-muted">No ID</span>}
                    {w.insuranceDocUrl ? <a className="text-teal underline" href={w.insuranceDocUrl} target="_blank" rel="noreferrer">Insurance</a> : <span className="text-muted">No insurance</span>}
                  </div>
                </div>
                <div className="flex items-center gap-2">
                  <Badge tone={w.verificationStatus === 'APPROVED' ? 'green' : w.verificationStatus === 'REJECTED' ? 'red' : 'amber'}>{w.verificationStatus}</Badge>
                  {w.verificationStatus !== 'APPROVED' && <Button onClick={() => act(w.userId, 'approve')}>Approve</Button>}
                  {w.verificationStatus !== 'REJECTED' && (
                    <Button variant="ghost" onClick={() => setRejecting(rejecting === w.userId ? null : w.userId)}>Reject</Button>
                  )}
                </div>
              </div>
              {rejecting === w.userId && (
                <div className="mt-3 space-y-2">
                  <Textarea rows={2} placeholder="Reason shown to the worker (optional)" value={reason} onChange={(e) => setReason(e.target.value)} />
                  <Button variant="danger" onClick={() => act(w.userId, 'reject')}>Confirm rejection</Button>
                </div>
              )}
            </Card>
          ))}
        </div>
      )}
    </>
  );
}
