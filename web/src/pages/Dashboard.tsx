import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api';
import { useApp } from '../context';
import { g } from '../format';
import type { Dashboard as D } from '../types';
import { ErrorBox, Loading, RiskChip } from '../components/ui';
import { TxTable } from '../components/TxTable';

export function Dashboard() {
  const { me, version } = useApp();
  const [d, setD] = useState<D | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api<{ data: D }>('/dashboard').then((r) => setD(r.data)).catch((e) => setError(e.message));
  }, [version]);

  if (error) return <ErrorBox error={error} />;
  if (!d) return <Loading />;
  const isJ = me.role === 'jeweller';
  const max = Math.max(0.001, ...d.partners.map((p) => Math.abs(p.balance_g)));

  return (
    <div className="page">
      <h1 className="page-title">{isJ ? 'Gold with your karigars' : 'Gold you are holding'}</h1>

      <section className="tiles">
        <div className="tile tile-hero">
          <span className="tile-label">Fine gold outstanding</span>
          <span className="tile-value num">{g(d.gold_outstanding_g)}</span>
          <span className="tile-sub">Across {d.partners.length} {isJ ? 'karigars' : 'jewellers'} · approved entries only</span>
        </div>
        <Link to="/ledger?tab=mine" className={`tile ${d.pending.needs_my_approval ? 'tile-attn' : ''}`}>
          <span className="tile-label">Needs your approval</span>
          <span className="tile-value">{d.pending.needs_my_approval + d.pending.amendments_for_me}</span>
          <span className="tile-sub">{d.pending.amendments_for_me} correction request{d.pending.amendments_for_me === 1 ? '' : 's'} · {d.pending.waiting_for_partner} waiting on others</span>
        </Link>
        <Link to="/orders" className={`tile ${d.jobs_at_risk.length ? 'tile-attn' : ''}`}>
          <span className="tile-label">Orders at risk</span>
          <span className="tile-value">{d.jobs_at_risk.length}</span>
          <span className="tile-sub">of {d.open_jobs} open customer orders</span>
        </Link>
        <div className="tile">
          <span className="tile-label">This month</span>
          <span className="tile-value tile-value-sm num">↑ {g(d.month.issued_fine_g, 1)} · ↓ {g(d.month.returned_fine_g, 1)}</span>
          <span className="tile-sub">Issued · returned (fine) · {d.month.wastage_alerts} wastage alert{d.month.wastage_alerts === 1 ? '' : 's'}</span>
        </div>
      </section>

      <div className="cols">
        <section className="card">
          <header className="card-head"><h2>Balance by {isJ ? 'karigar' : 'jeweller'}</h2><span className="muted small">fine gold held</span></header>
          <div className="bars">
            {d.partners.map((p) => (
              <Link to={isJ ? `/karigars/${p.id}` : '/ledger'} key={p.id} className="bar-row" title={`${p.name}: ${g(p.balance_g)} fine gold, ${p.open_jobs} open orders`}>
                <span className="bar-name">{isJ ? p.name : p.business_name ?? p.name}<em>{p.open_jobs} open order{p.open_jobs === 1 ? '' : 's'}</em></span>
                <span className="bar-track"><span className={`bar-fill ${p.balance_g < 0 ? 'bar-neg' : ''}`} style={{ width: `${(Math.abs(p.balance_g) / max) * 100}%` }} /></span>
                <span className="bar-val num">{g(p.balance_g)}</span>
              </Link>
            ))}
          </div>
        </section>

        <section className="card">
          <header className="card-head"><h2>Delivery deadlines</h2><Link to="/orders" className="link small">All orders →</Link></header>
          {d.jobs_at_risk.length === 0 ? <div className="empty">All orders on track.</div> : (
            <ul className="risk-list">
              {d.jobs_at_risk.map((j) => (
                <li key={j.id}>
                  <div className="risk-top"><RiskChip level={j.risk.level} /><span className="muted small">{j.code} · due {j.due_date}</span></div>
                  <div className="risk-title">{j.item_description} <span className="muted">for {j.customer_name}</span></div>
                  <div className="risk-why">{isJ ? j.karigar.name : j.jeweller.business_name} · {j.risk.reason}</div>
                  <div className="progress" aria-label={`${j.risk.progress}% returned`}><span style={{ width: `${j.risk.progress}%` }} /></div>
                </li>
              ))}
            </ul>
          )}
        </section>
      </div>

      <section className="card">
        <header className="card-head"><h2>Recent activity</h2><Link to="/ledger" className="link small">Full ledger →</Link></header>
        <TxTable rows={d.recent} />
      </section>
    </div>
  );
}
