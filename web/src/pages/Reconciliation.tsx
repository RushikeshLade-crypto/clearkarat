import { useEffect, useState } from 'react';
import { api } from '../api';
import { useApp } from '../context';
import { date, g } from '../format';
import type { ReconRow } from '../types';
import { Empty, ErrorBox, Loading, TypeBadge } from '../components/ui';

const thisMonth = () => new Date().toISOString().slice(0, 7);

export function Reconciliation() {
  const { me, version, openTx } = useApp();
  const [month, setMonth] = useState(thisMonth());
  const [rows, setRows] = useState<ReconRow[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    setRows(null);
    api<{ data: ReconRow[] }>('/reconciliation', { query: { month } }).then((r) => setRows(r.data)).catch((e) => setError(e.message));
  }, [month, version]);

  const label = new Date(`${month}-01T00:00:00`).toLocaleDateString('en-IN', { month: 'long', year: 'numeric' });

  return (
    <div className="page">
      <div className="page-head">
        <h1 className="page-title">Monthly settlement · {label}</h1>
        <div className="actions">
          <input type="month" value={month} onChange={(e) => setMonth(e.target.value)} aria-label="Month" />
          <button className="btn btn-ghost" onClick={() => window.print()}>Print statements</button>
        </div>
      </div>
      <ErrorBox error={error} />
      {!rows ? <Loading /> : rows.length === 0 ? <Empty>No partners yet.</Empty> : rows.map((r) => (
        <section className="card statement" key={r.partner.id}>
          <header className="card-head">
            <h2>{me.role === 'jeweller' ? r.partner.name : r.partner.business_name ?? r.partner.name}</h2>
            <span className={`chip ${r.chain.valid ? 'chip-approved' : 'chip-rejected'}`}>{r.chain.valid ? `✓ ${r.chain.entries} entries verified` : '✕ Chain broken'}</span>
          </header>
          <div className="recon">
            <div><span>Opening balance</span><strong className="num">{g(r.opening_g)}</strong></div>
            <div><span>+ Gold issued (fine)</span><strong className="num">{g(r.issued_g)}</strong></div>
            <div><span>− Work returned (fine)</span><strong className="num">{g(r.returned_g)}</strong></div>
            <div><span>− Wastage <em>agreed {g(r.allowed_wastage_g)}</em></span><strong className={`num ${r.excess_wastage_g > 0 ? 'warn-text' : ''}`}>{g(r.wastage_g)}</strong></div>
            {r.adjustments_g !== 0 && <div><span>± Corrections</span><strong className="num">{g(r.adjustments_g)}</strong></div>}
            <div className="recon-total"><span>Closing balance with karigar</span><strong className="num">{g(r.closing_g)}</strong></div>
          </div>
          <div className={`proposal proposal-${r.proposal.action}`}>
            <div className="proposal-title">Settlement proposal</div>
            {r.proposal.notes.map((n, i) => <p key={i}>{n}</p>)}
          </div>
          {r.entries.length > 0 && (
            <details>
              <summary>{r.entries.length} approved entries this month</summary>
              <table className="mini">
                <thead><tr><th>Entry</th><th>Type</th><th>Date</th><th className="r">Gross</th><th className="r">Fine</th><th className="r">Wastage</th><th className="r">Effect</th></tr></thead>
                <tbody>
                  {r.entries.map((e) => (
                    <tr key={e.id} className={`clickable ${e.corrected ? 'row-muted' : ''}`} onClick={() => openTx(e.id)}>
                      <td className="mono">{e.code}{e.corrected && ' ↺'}</td><td><TypeBadge type={e.type} /></td><td>{date(e.approved_at)}</td>
                      <td className="r num">{g(e.gross_g)}</td><td className="r num">{g(e.fine_g)}</td><td className="r num">{e.wastage_g ? g(e.wastage_g) : '-'}</td>
                      <td className="r num">{e.balance_effect_g >= 0 ? '+' : '−'}{g(Math.abs(e.balance_effect_g))}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </details>
          )}
        </section>
      ))}
    </div>
  );
}
