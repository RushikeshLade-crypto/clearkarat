import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api } from '../api';
import { useApp } from '../context';
import { date, dateTime, g, shortHash } from '../format';
import type { ChainResult, Partner, Transaction, TrustProfile } from '../types';
import { Empty, ErrorBox, Field, Loading, Modal } from '../components/ui';
import { TxTable } from '../components/TxTable';

export function Karigars() {
  const { version, changed } = useApp();
  const [rows, setRows] = useState<Partner[] | null>(null);
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api<{ data: Partner[] }>('/partners').then((r) => setRows(r.data)).catch((e) => setError(e.message));
  }, [version]);

  return (
    <div className="page">
      <div className="page-head">
        <h1 className="page-title">Karigars</h1>
        <button className="btn btn-secondary" onClick={() => setAdding(true)}>+ Add karigar</button>
      </div>
      <ErrorBox error={error} />
      {!rows ? <Loading /> : rows.length === 0 ? <Empty>Add your first karigar to start issuing gold.</Empty> : (
        <div className="cards">
          {rows.map((k) => (
            <Link key={k.id} to={`/karigars/${k.id}`} className="card person">
              <div className="person-name">{k.name}{k.name_local && <span>{k.name_local}</span>}</div>
              <div className="person-bal num">{g(k.balance_g)}<em>fine gold held</em></div>
              <div className="person-meta">
                <span>{k.open_jobs} open order{k.open_jobs === 1 ? '' : 's'}</span>
                <span>{k.pending_entries} pending</span>
                <span>Wastage {k.default_wastage_percent}%</span>
              </div>
              <div className="muted small">Last activity {date(k.last_activity_at)}</div>
            </Link>
          ))}
        </div>
      )}
      {adding && <AddKarigar onClose={() => setAdding(false)} onDone={() => { setAdding(false); changed(); }} />}
    </div>
  );
}

function AddKarigar({ onClose, onDone }: { onClose: () => void; onDone: () => void }) {
  const [f, setF] = useState({ name: '', name_local: '', phone: '', city: '', default_wastage_percent: '2.5', language: 'mr' });
  const [error, setError] = useState<string | null>(null);
  const [created, setCreated] = useState<boolean | null>(null);

  const save = async () => {
    setError(null);
    try {
      const r = await api<{ account_created: boolean }>('/partners', { body: { ...f, default_wastage_percent: parseFloat(f.default_wastage_percent) || 0 } });
      setCreated(r.account_created);
    } catch (e) {
      setError((e as Error).message);
    }
  };

  if (created !== null) {
    return (
      <Modal title="Karigar added" onClose={onDone}>
        <p className="lead">{created ? `An account was created for ${f.name}. They can sign in to the app with phone ${f.phone} and the starting password "karigar123".` : `${f.name} already had a ClearKarat account and is now linked to you.`}</p>
        <div className="actions"><button className="btn" onClick={onDone}>Done</button></div>
      </Modal>
    );
  }

  return (
    <Modal title="Add a karigar" onClose={onClose}>
      <div className="grid2">
        <Field label="Name"><input value={f.name} onChange={(e) => setF({ ...f, name: e.target.value })} placeholder="Ramesh Sonar" /></Field>
        <Field label="Name in Marathi / Hindi" hint="Helps voice entry recognise them"><input value={f.name_local} onChange={(e) => setF({ ...f, name_local: e.target.value })} placeholder="रमेश सोनार" /></Field>
        <Field label="Mobile number"><input value={f.phone} onChange={(e) => setF({ ...f, phone: e.target.value })} inputMode="tel" /></Field>
        <Field label="City"><input value={f.city} onChange={(e) => setF({ ...f, city: e.target.value })} /></Field>
        <Field label="Default wastage %" hint="Agreed upfront; can be set per order too"><input value={f.default_wastage_percent} onChange={(e) => setF({ ...f, default_wastage_percent: e.target.value })} inputMode="decimal" /></Field>
        <Field label="App language">
          <select value={f.language} onChange={(e) => setF({ ...f, language: e.target.value })}>
            <option value="mr">मराठी</option><option value="hi">हिंदी</option><option value="en">English</option>
          </select>
        </Field>
      </div>
      <ErrorBox error={error} />
      <div className="actions"><button className="btn" onClick={save}>Add karigar</button></div>
    </Modal>
  );
}

export function KarigarDetail() {
  const { id } = useParams();
  const kid = Number(id);
  const { version, newEntry } = useApp();
  const [profile, setProfile] = useState<TrustProfile | null>(null);
  const [txs, setTxs] = useState<Transaction[] | null>(null);
  const [chain, setChain] = useState<(ChainResult & { at: string }) | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api<{ data: TrustProfile }>(`/karigars/${kid}/profile`).then((r) => setProfile(r.data)).catch((e) => setError(e.message));
    api<{ data: Transaction[] }>('/transactions', { query: { partner_id: kid, limit: 200 } }).then((r) => setTxs(r.data)).catch((e) => setError(e.message));
    setChain(null);
  }, [kid, version]);

  const verify = () =>
    api<{ data: ChainResult }>('/ledger/verify', { query: { partner_id: kid } })
      .then((r) => setChain({ ...r.data, at: new Date().toISOString() }))
      .catch((e) => setError(e.message));

  if (error) return <ErrorBox error={error} />;
  if (!profile || !txs) return <Loading />;
  const p = profile;
  const pct = (v: number | null) => (v === null ? '-' : `${v}%`);

  return (
    <div className="page">
      <div className="page-head">
        <div>
          <Link to="/karigars" className="link small">← Karigars</Link>
          <h1 className="page-title">{p.karigar.name} <span className="muted">{p.karigar.name_local}</span></h1>
        </div>
        <div className="actions">
          <button className="btn btn-secondary" onClick={() => newEntry({ type: 'issue', partnerId: kid })}>Issue gold</button>
          <button className="btn btn-ghost" onClick={() => newEntry({ type: 'return', partnerId: kid })}>Record return</button>
        </div>
      </div>

      <section className="card">
        <header className="card-head"><h2>Work history</h2><span className="muted small">{p.note}</span></header>
        <div className="stats">
          <div><span>Verified entries</span><strong>{p.verified_entries}</strong></div>
          <div><span>Gold handled</span><strong className="num">{g(p.gold_handled_g, 1)}</strong></div>
          <div><span>Orders completed</span><strong>{p.jobs_completed}</strong></div>
          <div><span>On-time delivery</span><strong>{pct(p.on_time_delivery_percent)}</strong></div>
          <div><span>Average wastage</span><strong>{pct(p.average_wastage_percent)}</strong></div>
          <div><span>Returns within agreed wastage</span><strong>{pct(p.returns_within_agreed_wastage_percent)}</strong></div>
          <div><span>Corrections agreed</span><strong>{p.corrections}</strong></div>
          <div><span>Member since</span><strong>{date(p.karigar.member_since)}</strong></div>
        </div>
      </section>

      <section className="card">
        <header className="card-head">
          <h2>Tamper check</h2>
          <button className="btn btn-secondary" onClick={verify}>Verify ledger chain</button>
        </header>
        {!chain ? (
          <p className="muted">Recomputes the fingerprint (SHA-256 hash) of every approved entry between you and {p.karigar.name}. If any approved entry was changed, deleted or reordered, the check fails at that entry.</p>
        ) : chain.valid ? (
          <div className="banner banner-good">✓ All {chain.entries} approved entries verified · latest hash {shortHash(chain.head_hash)} · checked {dateTime(chain.at)}</div>
        ) : (
          <div className="banner banner-bad">✕ Chain broken at entry #{chain.broken_at} ({chain.broken_code}): {chain.reason}</div>
        )}
      </section>

      <section className="card">
        <header className="card-head"><h2>Ledger with {p.karigar.name}</h2></header>
        <TxTable rows={txs} />
      </section>
    </div>
  );
}
