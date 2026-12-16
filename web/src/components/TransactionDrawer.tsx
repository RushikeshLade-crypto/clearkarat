import { useCallback, useEffect, useState } from 'react';
import { api } from '../api';
import { useApp } from '../context';
import { PURITIES, dateTime, g, shortHash } from '../format';
import type { Amendment, Transaction } from '../types';
import { ErrorBox, Field, Loading, StatusChip, TypeBadge } from './ui';
import { QrChallan } from './QrChallan';

export function TransactionDrawer({ id, onClose }: { id: number; onClose: () => void }) {
  const { me, changed, openTx } = useApp();
  const [tx, setTx] = useState<Transaction | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [mode, setMode] = useState<'view' | 'reject' | 'amend' | 'declineAmend'>('view');
  const [reason, setReason] = useState('');
  const [am, setAm] = useState({ gross: '', purity: '', wastage: '', notes: '' });

  const load = useCallback(() => {
    setError(null);
    api<{ data: Transaction }>(`/transactions/${id}`).then((r) => setTx(r.data)).catch((e) => setError(e.message));
  }, [id]);

  useEffect(() => {
    setTx(null);
    setMode('view');
    load();
  }, [load]);

  const act = async (path: string, body?: unknown, method?: string) => {
    setBusy(true);
    setError(null);
    try {
      await api(path, { body, method });
      changed();
      setMode('view');
      setReason('');
      if (method === 'DELETE') onClose();
      else load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  };

  const partnerName = (t: Transaction) => (me.role === 'jeweller' ? t.karigar.name : t.jeweller.business_name ?? t.jeweller.name);
  const waitingFor = (t: Transaction) => (t.approver_id === me.id ? 'you' : partnerName(t));

  return (
    <aside className="drawer" aria-label="Transaction">
      <header className="drawer-head">
        <div>
          <div className="drawer-code">{tx?.code ?? '…'}</div>
          {tx && <div className="drawer-sub"><TypeBadge type={tx.type} /> <StatusChip status={tx.status} superseded={!!tx.superseded_by_id} /></div>}
        </div>
        <button className="icon-btn" onClick={onClose} aria-label="Close">✕</button>
      </header>
      <div className="drawer-body">
        <ErrorBox error={error} />
        {!tx ? <Loading /> : (
          <>
            {tx.status === 'pending' && (
              <div className={`banner ${tx.can.approve ? 'banner-action' : ''}`}>
                {tx.can.approve
                  ? `${partnerName(tx)} recorded this. Check the weight and purity against the packet, then approve.`
                  : `Waiting for ${waitingFor(tx)} to approve.`}
              </div>
            )}
            {tx.status === 'rejected' && <div className="banner banner-bad">Rejected: {tx.rejected_reason}</div>}
            {tx.superseded_by_id && (
              <div className="banner">This entry was corrected by mutual agreement. <button className="link" onClick={() => openTx(tx.superseded_by_id!)}>Open the corrected entry →</button></div>
            )}
            {tx.amends_id && <div className="banner">Corrected version of an earlier entry. <button className="link" onClick={() => openTx(tx.amends_id!)}>See original →</button></div>}
            {tx.wastage_exceeds_agreement && (
              <div className="banner banner-warn">▲ Wastage claimed ({g(tx.wastage_g)}) is {g(tx.wastage_g - tx.allowed_wastage_g)} above the agreed {g(tx.allowed_wastage_g)}.</div>
            )}

            {/* Actions */}
            {mode === 'view' && (
              <div className="actions actions-left">
                {tx.can.approve && <button className="btn" disabled={busy} onClick={() => act(`/transactions/${tx.id}/approve`)}>✓ Approve</button>}
                {tx.can.reject && <button className="btn btn-danger-ghost" disabled={busy} onClick={() => setMode('reject')}>Reject</button>}
                {tx.can.submit && <button className="btn" disabled={busy} onClick={() => act(`/transactions/${tx.id}/submit`)}>Send for approval</button>}
                {tx.can.withdraw && <button className="btn btn-ghost" disabled={busy} onClick={() => act(`/transactions/${tx.id}/withdraw`)}>Withdraw to draft</button>}
                {tx.can.delete && <button className="btn btn-danger-ghost" disabled={busy} onClick={() => act(`/transactions/${tx.id}`, undefined, 'DELETE')}>Delete draft</button>}
                {tx.can.amend && <button className="btn btn-ghost" onClick={() => setMode('amend')}>Request correction</button>}
                <button className="btn btn-ghost" onClick={() => window.print()}>Print challan</button>
              </div>
            )}
            {mode === 'reject' && (
              <div className="inline-form">
                <Field label="Why are you rejecting this?"><input autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder="e.g. Packet weighs 49.6 g, not 50 g" /></Field>
                <div className="actions actions-left">
                  <button className="btn btn-danger" disabled={busy || !reason.trim()} onClick={() => act(`/transactions/${tx.id}/reject`, { reason })}>Reject entry</button>
                  <button className="btn btn-ghost" onClick={() => setMode('view')}>Cancel</button>
                </div>
              </div>
            )}
            {mode === 'amend' && (
              <div className="inline-form">
                <p className="muted">Approved entries are locked. Propose corrected values; the change happens only if {partnerName(tx)} agrees. The original stays in the history.</p>
                <div className="grid2">
                  <Field label="Gross weight (g)"><input inputMode="decimal" placeholder={String(tx.gross_weight_g)} value={am.gross} onChange={(e) => setAm({ ...am, gross: e.target.value })} /></Field>
                  <Field label="Purity">
                    <select value={am.purity} onChange={(e) => setAm({ ...am, purity: e.target.value })}>
                      <option value="">Keep {tx.purity_label}</option>
                      {PURITIES.map((p) => <option key={p.value} value={p.value}>{p.label}</option>)}
                    </select>
                  </Field>
                  {tx.type === 'return' && <Field label="Wastage (g)"><input inputMode="decimal" placeholder={String(tx.wastage_g)} value={am.wastage} onChange={(e) => setAm({ ...am, wastage: e.target.value })} /></Field>}
                  <Field label="Reason (required)"><input value={reason} onChange={(e) => setReason(e.target.value)} placeholder="e.g. Re-weighed on calibrated scale" /></Field>
                </div>
                <div className="actions actions-left">
                  <button className="btn" disabled={busy || !reason.trim()} onClick={() => act(`/transactions/${tx.id}/amendments`, {
                    reason,
                    gross_weight_g: am.gross ? parseFloat(am.gross) : null,
                    purity: am.purity || null,
                    wastage_g: am.wastage ? parseFloat(am.wastage) : null,
                  })}>Send correction request</button>
                  <button className="btn btn-ghost" onClick={() => setMode('view')}>Cancel</button>
                </div>
              </div>
            )}

            {tx.pending_amendment && (
              <AmendmentCard
                am={tx.pending_amendment}
                busy={busy}
                declining={mode === 'declineAmend'}
                reason={reason}
                setReason={setReason}
                onApprove={() => act(`/amendments/${tx.pending_amendment!.id}/approve`)}
                onDecline={() => (mode === 'declineAmend' ? act(`/amendments/${tx.pending_amendment!.id}/reject`, { reason }) : setMode('declineAmend'))}
              />
            )}

            <QrChallan tx={tx} />

            <dl className="kv">
              <dt>Jeweller</dt><dd>{tx.jeweller.business_name ?? tx.jeweller.name}</dd>
              <dt>Karigar</dt><dd>{tx.karigar.name}</dd>
              <dt>Recorded by</dt><dd>{tx.created_by === me.id ? 'You' : partnerName(tx)} · {dateTime(tx.created_at)} · via {tx.source}</dd>
              {tx.approved_at && <><dt>Approved</dt><dd>{dateTime(tx.approved_at)}</dd></>}
              <dt>Balance effect</dt><dd className="num">{tx.balance_effect_g >= 0 ? '+' : '−'}{g(Math.abs(tx.balance_effect_g))} with karigar</dd>
              {tx.notes && <><dt>Notes</dt><dd>{tx.notes}</dd></>}
              {tx.entry_hash && (
                <>
                  <dt>Chain position</dt><dd>#{tx.sequence}</dd>
                  <dt>Previous hash</dt><dd className="mono">{shortHash(tx.prev_hash)}</dd>
                  <dt>Entry hash</dt><dd className="mono">{shortHash(tx.entry_hash)}</dd>
                </>
              )}
            </dl>
          </>
        )}
      </div>
    </aside>
  );
}

function AmendmentCard({ am, busy, declining, reason, setReason, onApprove, onDecline }: {
  am: Amendment; busy: boolean; declining: boolean; reason: string; setReason: (s: string) => void; onApprove: () => void; onDecline: () => void;
}) {
  const rows: [string, string, string][] = [];
  if (am.proposed.gross_weight_g !== undefined) rows.push(['Gross weight', g(am.current?.gross_weight_g), g(Number(am.proposed.gross_weight_g))]);
  if (am.proposed.purity !== undefined) rows.push(['Purity', String(am.current?.purity_fineness), String(am.proposed.purity)]);
  if (am.proposed.wastage_g !== undefined) rows.push(['Wastage', g(am.current?.wastage_g), g(Number(am.proposed.wastage_g))]);
  if (am.proposed.notes !== undefined) rows.push(['Notes', am.current?.notes ?? '-', am.proposed.notes]);
  return (
    <div className="amend">
      <div className="amend-title">Correction requested by {am.requested_by.name}</div>
      <div className="muted">“{am.reason}”</div>
      <table className="mini">
        <thead><tr><th></th><th>Approved</th><th>Proposed</th></tr></thead>
        <tbody>{rows.map(([k, a, b]) => <tr key={k}><td>{k}</td><td className="num">{a}</td><td className="num strong">{b}</td></tr>)}</tbody>
      </table>
      {am.can_respond ? (
        <>
          {declining && <Field label="Reason for declining"><input autoFocus value={reason} onChange={(e) => setReason(e.target.value)} /></Field>}
          <div className="actions actions-left">
            {!declining && <button className="btn" disabled={busy} onClick={onApprove}>✓ Agree to correction</button>}
            <button className="btn btn-danger-ghost" disabled={busy || (declining && !reason.trim())} onClick={onDecline}>{declining ? 'Decline correction' : 'Decline'}</button>
          </div>
        </>
      ) : <div className="muted">Waiting for the other party to respond.</div>}
    </div>
  );
}
