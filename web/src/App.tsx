import { useCallback, useEffect, useMemo, useState } from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { api, auth, setUnauthorizedHandler } from './api';
import { AppContext, type AppCtx } from './context';
import type { Me } from './types';
import { Layout } from './components/Layout';
import { EntryForm, type EntryPreset } from './components/EntryForm';
import { TransactionDrawer } from './components/TransactionDrawer';
import { Loading } from './components/ui';
import { Login } from './pages/Login';
import { Dashboard } from './pages/Dashboard';
import { Ledger } from './pages/Ledger';
import { KarigarDetail, Karigars } from './pages/Karigars';
import { Orders } from './pages/Orders';
import { Reconciliation } from './pages/Reconciliation';

export default function App() {
  const [me, setMe] = useState<Me | null>(null);
  const [booting, setBooting] = useState(!!auth.token);
  const [version, setVersion] = useState(0);
  const [txId, setTxId] = useState<number | null>(null);
  const [entry, setEntry] = useState<EntryPreset | null>(null);

  const logout = useCallback(() => {
    api('/auth/logout', { body: {} }).catch(() => {});
    auth.set(null);
    setMe(null);
  }, []);

  useEffect(() => {
    setUnauthorizedHandler(() => { auth.set(null); setMe(null); });
    if (!auth.token) return;
    api<{ user: Me }>('/me').then((r) => setMe(r.user)).catch(() => auth.set(null)).finally(() => setBooting(false));
  }, []);

  const ctx = useMemo<AppCtx | null>(() => me && {
    me,
    logout,
    version,
    changed: () => setVersion((v) => v + 1),
    openTx: (id) => setTxId(id),
    newEntry: (preset) => setEntry(preset ?? {}),
  }, [me, logout, version]);

  if (booting) return <Loading />;
  if (!me || !ctx) return <Login onLogin={setMe} />;

  return (
    <AppContext.Provider value={ctx}>
      <BrowserRouter>
        <Layout>
          <Routes>
            <Route path="/" element={<Dashboard />} />
            <Route path="/ledger" element={<Ledger />} />
            <Route path="/karigars" element={<Karigars />} />
            <Route path="/karigars/:id" element={<KarigarDetail />} />
            <Route path="/orders" element={<Orders />} />
            <Route path="/reconciliation" element={<Reconciliation />} />
            <Route path="*" element={<Navigate to="/" />} />
          </Routes>
        </Layout>
        {txId !== null && <TransactionDrawer id={txId} onClose={() => setTxId(null)} />}
        {entry && <EntryForm preset={entry} onClose={() => setEntry(null)} />}
      </BrowserRouter>
    </AppContext.Provider>
  );
}
