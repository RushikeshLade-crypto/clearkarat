import { useEffect, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import { api } from '../api';
import { useApp } from '../context';
import type { Transaction } from '../types';
import { ErrorBox, Loading } from '../components/ui';
import { TxTable } from '../components/TxTable';

const TABS = [
  { key: 'mine', label: 'Needs my approval', query: { needs_my_action: 1 } },
  { key: 'pending', label: 'Awaiting approval', query: { status: 'pending' } },
  { key: 'approved', label: 'Approved', query: { status: 'approved' } },
  { key: 'drafts', label: 'My drafts', query: { status: 'draft' } },
  { key: 'all', label: 'All', query: {} },
] as const;

export function Ledger() {
  const { version } = useApp();
  const [params, setParams] = useSearchParams();
  const tab = TABS.find((t) => t.key === params.get('tab')) ?? TABS[4];
  const [rows, setRows] = useState<Transaction[] | null>(null);
  const [corrections, setCorrections] = useState<Transaction[]>([]);
  const [q, setQ] = useState('');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    setRows(null);
    api<{ data: Transaction[] }>('/transactions', { query: { ...tab.query, q, limit: 200 } })
      .then((r) => setRows(r.data))
      .catch((e) => setError(e.message));
    if (tab.key === 'mine') {
      // approved entries with a correction waiting for me
      api<{ data: { transaction_id: number }[] }>('/amendments', { query: { needs_my_action: 1 } })
        .then(async (r) => {
          const txs = await Promise.all(r.data.map((a) => api<{ data: Transaction }>(`/transactions/${a.transaction_id}`)));
          setCorrections(txs.map((t) => t.data));
        })
        .catch(() => setCorrections([]));
    } else {
      setCorrections([]);
    }
  }, [tab, q, version]);

  return (
    <div className="page">
      <h1 className="page-title">Gold ledger</h1>
      <div className="toolbar">
        <div className="tabs">
          {TABS.map((t) => (
            <button key={t.key} className={t.key === tab.key ? 'on' : ''} onClick={() => setParams({ tab: t.key })}>{t.label}</button>
          ))}
        </div>
        <input className="search" placeholder="Search entry code…" value={q} onChange={(e) => setQ(e.target.value)} />
      </div>
      <ErrorBox error={error} />
      {!rows ? <Loading /> : (
        <section className="card">
          <TxTable rows={[...corrections, ...rows]} empty={tab.key === 'mine' ? 'Nothing waiting for you. 🎉' : 'No entries here.'} />
        </section>
      )}
    </div>
  );
}
