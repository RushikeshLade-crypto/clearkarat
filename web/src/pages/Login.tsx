import { useState } from 'react';
import { api, auth } from '../api';
import type { Me } from '../types';
import { ErrorBox, Field } from '../components/ui';

export function Login({ onLogin }: { onLogin: (me: Me) => void }) {
  const [phone, setPhone] = useState('9000000001');
  const [password, setPassword] = useState('password');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const res = await api<{ token: string; user: Me }>('/auth/login', { body: { phone, password, device_name: 'web' } });
      auth.set(res.token);
      onLogin(res.user);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="login">
      <div className="login-side">
        <div className="logo logo-lg"><span className="logo-mark">◆</span> ClearKarat</div>
        <p className="login-tag">One gold ledger that the jeweller and karigar both sign.</p>
        <ul className="login-points">
          <li>Every handover approved by both sides</li>
          <li>QR challan on every gold packet</li>
          <li>Approved entries can never be quietly changed</li>
        </ul>
      </div>
      <form className="login-card" onSubmit={submit}>
        <h1>Sign in</h1>
        <Field label="Phone number"><input value={phone} onChange={(e) => setPhone(e.target.value)} autoComplete="username" /></Field>
        <Field label="Password"><input type="password" value={password} onChange={(e) => setPassword(e.target.value)} autoComplete="current-password" /></Field>
        <ErrorBox error={error} />
        <button className="btn btn-block" disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
        <p className="muted small">Demo: jeweller 9000000001, karigars 9000000002–4. Password: password</p>
      </form>
    </div>
  );
}
