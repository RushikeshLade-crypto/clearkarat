import { useEffect, useMemo, useState } from 'react';
import { api } from '../api';
import { useApp } from '../context';
import { PURITIES, fineOf, g } from '../format';
import type { Draft, Job, Partner, Transaction } from '../types';
import { ErrorBox, Field, Modal } from './ui';
import { VoiceInput } from './VoiceInput';
import { QrChallan } from './QrChallan';

export interface EntryPreset {
  type?: 'issue' | 'return';
  partnerId?: number;
  jobId?: number;
}

export function EntryForm({ preset, onClose }: { preset: EntryPreset; onClose: () => void }) {
  const { me, changed } = useApp();
  const isJeweller = me.role === 'jeweller';
  const [partners, setPartners] = useState<Partner[]>([]);
  const [jobs, setJobs] = useState<Job[]>([]);
  const [type, setType] = useState<'issue' | 'return'>(preset.type ?? (isJeweller ? 'issue' : 'return'));
  const [partnerId, setPartnerId] = useState<number | ''>(preset.partnerId ?? '');
  const [jobId, setJobId] = useState<number | ''>(preset.jobId ?? '');
  const [gross, setGross] = useState('');
  const [purity, setPurity] = useState(916);
  const [wastage, setWastage] = useState('');
  const [notes, setNotes] = useState('');
  const [source, setSource] = useState<'manual' | 'voice'>('manual');
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [created, setCreated] = useState<Transaction | null>(null);

  useEffect(() => {
    api<{ data: Partner[] }>('/partners').then((r) => setPartners(r.data)).catch((e) => setError(e.message));
    api<{ data: Job[] }>('/jobs', { query: { status: 'open' } }).then((r) => setJobs(r.data)).catch(() => {});
  }, []);

  const partnerJobs = useMemo(
    () => jobs.filter((j) => (isJeweller ? j.karigar.id : j.jeweller.id) === partnerId),
    [jobs, partnerId, isJeweller],
  );
  const job = partnerJobs.find((j) => j.id === jobId);
  const partner = partners.find((p) => p.id === partnerId);
  const wastagePct = job ? job.agreed_wastage_percent : partner?.default_wastage_percent ?? 0;

  const grossN = parseFloat(gross) || 0;
  const fine = fineOf(grossN, purity);
  const allowed = Math.round(fine * 1000 * wastagePct / 100) / 1000;
  const wastageN = wastage === '' ? allowed : parseFloat(wastage) || 0;
  const effect = type === 'issue' ? fine : -(fine + wastageN);

  const applyDraft = (d: Draft) => {
    if (d.type) setType(d.type);
    if (d.karigar_id) setPartnerId(d.karigar_id);
    if (d.gross_weight_g) setGross(String(d.gross_weight_g));
    if (d.purity_fineness) setPurity(d.purity_fineness);
    if (d.wastage_g !== null) setWastage(String(d.wastage_g));
    if (d.suggested_job && d.suggested_job.open_jobs === 1) setJobId(d.suggested_job.id);
    setNotes((n) => n || `Voice: "${d.raw_text}"`);
    setSource('voice');
  };

  const save = async (submit: boolean) => {
    setError(null);
    if (!partnerId) return setError(isJeweller ? 'Choose a karigar.' : 'Choose a jeweller.');
    if (grossN <= 0) return setError('Enter the gross weight in grams.');
    setSaving(true);
    try {
      const res = await api<{ data: Transaction }>('/transactions', {
        body: {
          type,
          [isJeweller ? 'karigar_id' : 'jeweller_id']: partnerId,
          job_order_id: jobId || null,
          gross_weight_g: grossN,
          purity,
          wastage_g: type === 'return' && wastage !== '' ? parseFloat(wastage) : null,
          notes: notes || null,
          source,
          submit,
        },
      });
      setCreated(res.data);
      changed();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setSaving(false);
    }
  };

  if (created) {
    return (
      <Modal title={created.status === 'draft' ? 'Draft saved' : 'Sent for approval'} onClose={onClose}>
        <p className="lead">
          {created.status === 'draft'
            ? 'Only you can see this draft. Send it for approval when ready.'
            : `${isJeweller ? created.karigar.name : created.jeweller.business_name ?? created.jeweller.name} has been notified. Print the challan and attach it to the gold packet; scanning it opens this entry.`}
        </p>
        <QrChallan tx={created} />
        <div className="actions">
          <button className="btn btn-secondary" onClick={() => window.print()}>Print challan</button>
          <button className="btn" onClick={onClose}>Done</button>
        </div>
      </Modal>
    );
  }

  return (
    <Modal title="New gold entry" onClose={onClose} wide>
      <VoiceInput onDraft={applyDraft} />

      <div className="seg" role="tablist" aria-label="Entry type">
        <button type="button" className={type === 'issue' ? 'on' : ''} onClick={() => setType('issue')}>→ Issue gold to karigar</button>
        <button type="button" className={type === 'return' ? 'on' : ''} onClick={() => setType('return')}>← Work returned</button>
      </div>

      <div className="grid2">
        <Field label={isJeweller ? 'Karigar' : 'Jeweller'}>
          <select value={partnerId} onChange={(e) => { setPartnerId(e.target.value ? Number(e.target.value) : ''); setJobId(''); }}>
            <option value="">Choose…</option>
            {partners.map((p) => (
              <option key={p.id} value={p.id}>{p.business_name ?? p.name}{p.name_local ? ` · ${p.name_local}` : ''}</option>
            ))}
          </select>
        </Field>
        <Field label="Customer order (optional)" hint={job ? `Agreed wastage ${job.agreed_wastage_percent}% · due ${job.due_date ?? '-'}` : partner ? `Default wastage ${partner.default_wastage_percent}%` : undefined}>
          <select value={jobId} onChange={(e) => setJobId(e.target.value ? Number(e.target.value) : '')} disabled={!partnerId}>
            <option value="">No order</option>
            {partnerJobs.map((j) => <option key={j.id} value={j.id}>{j.code} · {j.item_description} ({j.customer_name})</option>)}
          </select>
        </Field>
        <Field label="Gross weight (g)" hint="From the weighing scale, up to 3 decimals">
          <input inputMode="decimal" value={gross} onChange={(e) => setGross(e.target.value)} placeholder="50.000" />
        </Field>
        <Field label="Purity">
          <select value={purity} onChange={(e) => setPurity(Number(e.target.value))}>
            {PURITIES.some((p) => p.value === purity) ? null : <option value={purity}>{purity}</option>}
            {PURITIES.map((p) => <option key={p.value} value={p.value}>{p.label}</option>)}
          </select>
        </Field>
        {type === 'return' && (
          <Field label="Wastage claimed (g fine)" hint={`Agreed ${wastagePct}% = ${g(allowed)}. Leave blank to use the agreed amount.`}>
            <input inputMode="decimal" value={wastage} onChange={(e) => setWastage(e.target.value)} placeholder={allowed.toFixed(3)} />
          </Field>
        )}
        <Field label="Notes">
          <input value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="e.g. Bridal set, first lot" />
        </Field>
      </div>

      <div className="preview">
        <div><span>Fine gold</span><strong className="num">{g(fine)}</strong></div>
        {type === 'return' && (
          <div className={wastageN > allowed + 0.0005 ? 'warn' : ''}>
            <span>Wastage</span>
            <strong className="num">{g(wastageN)}</strong>
            {wastageN > allowed + 0.0005 && <em>▲ {g(wastageN - allowed)} above agreement</em>}
          </div>
        )}
        <div><span>Karigar's balance changes by</span><strong className="num">{effect >= 0 ? '+' : '−'}{g(Math.abs(effect))}</strong></div>
      </div>

      <ErrorBox error={error} />
      <div className="actions">
        <button className="btn btn-ghost" disabled={saving} onClick={() => save(false)}>Save draft</button>
        <button className="btn" disabled={saving} onClick={() => save(true)}>{saving ? 'Saving…' : 'Send for approval'}</button>
      </div>
    </Modal>
  );
}
