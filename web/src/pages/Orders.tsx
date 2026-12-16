import { useEffect, useState } from 'react';
import { api } from '../api';
import { useApp } from '../context';
import { g } from '../format';
import type { Job, Partner } from '../types';
import { Empty, ErrorBox, Field, Loading, Modal, RiskChip } from '../components/ui';

export function Orders() {
  const { me, version, changed, newEntry } = useApp();
  const isJ = me.role === 'jeweller';
  const [jobs, setJobs] = useState<Job[] | null>(null);
  const [status, setStatus] = useState('open');
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    setJobs(null);
    api<{ data: Job[] }>('/jobs', { query: { status } }).then((r) => setJobs(r.data)).catch((e) => setError(e.message));
  }, [status, version]);

  const setJobStatus = async (j: Job, s: string) => {
    try {
      await api(`/jobs/${j.id}/status`, { method: 'PATCH', body: { status: s } });
      changed();
    } catch (e) {
      setError((e as Error).message);
    }
  };

  return (
    <div className="page">
      <div className="page-head">
        <h1 className="page-title">Customer orders</h1>
        {isJ && <button className="btn btn-secondary" onClick={() => setAdding(true)}>+ New order</button>}
      </div>
      <div className="toolbar">
        <div className="tabs">
          {[['open', 'Open'], ['completed', 'Completed'], ['cancelled', 'Cancelled']].map(([k, l]) => (
            <button key={k} className={status === k ? 'on' : ''} onClick={() => setStatus(k)}>{l}</button>
          ))}
        </div>
      </div>
      <ErrorBox error={error} />
      {!jobs ? <Loading /> : jobs.length === 0 ? <Empty>No {status} orders.</Empty> : (
        <section className="card">
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr><th>Order</th><th>Item</th><th>Customer</th><th>{isJ ? 'Karigar' : 'Jeweller'}</th><th>Due</th><th>Risk</th><th className="r">Issued / returned (fine)</th><th>Wastage</th><th></th></tr>
              </thead>
              <tbody>
                {jobs.map((j) => (
                  <tr key={j.id}>
                    <td className="mono">{j.code}</td>
                    <td>{j.item_description}{j.occasion && <div className="muted small">{j.occasion}</div>}</td>
                    <td>{j.customer_name}</td>
                    <td>{isJ ? j.karigar.name : j.jeweller.business_name}</td>
                    <td>{j.due_date ?? '-'}{j.risk.days_left !== null && j.status === 'open' && <div className="muted small">{j.risk.days_left >= 0 ? `${j.risk.days_left} days left` : `${-j.risk.days_left} days late`}</div>}</td>
                    <td><RiskChip level={j.risk.level} /><div className="muted small">{j.risk.reason}</div></td>
                    <td className="r num">{g(j.risk.issued_g ?? 0, 2)} / {g(j.risk.returned_g ?? 0, 2)}<div className="progress"><span style={{ width: `${j.risk.progress}%` }} /></div></td>
                    <td>{j.agreed_wastage_percent}%</td>
                    <td className="row-actions">
                      {j.status === 'open' && (
                        <>
                          <button className="link" onClick={() => newEntry({ type: isJ ? 'issue' : 'return', partnerId: isJ ? j.karigar.id : j.jeweller.id, jobId: j.id })}>{isJ ? 'Issue gold' : 'Return work'}</button>
                          {isJ && <button className="link" onClick={() => setJobStatus(j, 'completed')}>Mark delivered</button>}
                        </>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
      {adding && <NewOrder onClose={() => setAdding(false)} onDone={() => { setAdding(false); changed(); }} />}
    </div>
  );
}

function NewOrder({ onClose, onDone }: { onClose: () => void; onDone: () => void }) {
  const [partners, setPartners] = useState<Partner[]>([]);
  const [f, setF] = useState({ karigar_id: '', customer_name: '', customer_phone: '', item_description: '', occasion: 'wedding', due_date: '', agreed_wastage_percent: '', expected_weight_g: '' });
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api<{ data: Partner[] }>('/partners').then((r) => setPartners(r.data)).catch(() => {});
  }, []);

  const pickKarigar = (id: string) => {
    const k = partners.find((p) => String(p.id) === id);
    setF((x) => ({ ...x, karigar_id: id, agreed_wastage_percent: x.agreed_wastage_percent || (k ? String(k.default_wastage_percent) : '') }));
  };

  const save = async () => {
    setError(null);
    try {
      await api('/jobs', {
        body: {
          ...f,
          karigar_id: Number(f.karigar_id),
          agreed_wastage_percent: parseFloat(f.agreed_wastage_percent),
          expected_weight_g: f.expected_weight_g ? parseFloat(f.expected_weight_g) : null,
          due_date: f.due_date || null,
        },
      });
      onDone();
    } catch (e) {
      setError((e as Error).message);
    }
  };

  return (
    <Modal title="New customer order" onClose={onClose}>
      <div className="grid2">
        <Field label="Item"><input value={f.item_description} onChange={(e) => setF({ ...f, item_description: e.target.value })} placeholder="Bridal necklace set" /></Field>
        <Field label="Karigar">
          <select value={f.karigar_id} onChange={(e) => pickKarigar(e.target.value)}>
            <option value="">Choose…</option>
            {partners.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
          </select>
        </Field>
        <Field label="Customer name"><input value={f.customer_name} onChange={(e) => setF({ ...f, customer_name: e.target.value })} /></Field>
        <Field label="Customer phone"><input value={f.customer_phone} onChange={(e) => setF({ ...f, customer_phone: e.target.value })} inputMode="tel" /></Field>
        <Field label="Occasion">
          <select value={f.occasion} onChange={(e) => setF({ ...f, occasion: e.target.value })}>
            {['wedding', 'engagement', 'festival', 'birthday', 'other'].map((o) => <option key={o} value={o}>{o}</option>)}
          </select>
        </Field>
        <Field label="Delivery date" hint="Wedding date or the day the customer collects"><input type="date" value={f.due_date} onChange={(e) => setF({ ...f, due_date: e.target.value })} /></Field>
        <Field label="Agreed wastage %" hint="Fixed now, before any gold moves"><input value={f.agreed_wastage_percent} onChange={(e) => setF({ ...f, agreed_wastage_percent: e.target.value })} inputMode="decimal" /></Field>
        <Field label="Expected weight (g)"><input value={f.expected_weight_g} onChange={(e) => setF({ ...f, expected_weight_g: e.target.value })} inputMode="decimal" /></Field>
      </div>
      <ErrorBox error={error} />
      <div className="actions"><button className="btn" onClick={save}>Create order</button></div>
    </Modal>
  );
}
