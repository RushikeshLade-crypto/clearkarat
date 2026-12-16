import { useEffect, useState, type ReactNode } from 'react';
import { NavLink } from 'react-router-dom';
import { api } from '../api';
import { useApp } from '../context';
import { dateTime } from '../format';
import type { AppNotification } from '../types';

const NAV = [
  { to: '/', label: 'Dashboard', icon: '◫' },
  { to: '/ledger', label: 'Gold ledger', icon: '≡' },
  { to: '/karigars', label: 'Karigars', icon: '◎', jewellerOnly: true },
  { to: '/orders', label: 'Customer orders', icon: '◷' },
  { to: '/reconciliation', label: 'Monthly settlement', icon: '⚖' },
];

export function Layout({ children }: { children: ReactNode }) {
  const { me, logout, newEntry, version, openTx } = useApp();
  const [notes, setNotes] = useState<AppNotification[]>([]);
  const [unread, setUnread] = useState(0);
  const [open, setOpen] = useState(false);

  useEffect(() => {
    const load = () =>
      api<{ data: AppNotification[]; unread: number }>('/notifications')
        .then((r) => { setNotes(r.data); setUnread(r.unread); })
        .catch(() => {});
    load();
    const t = window.setInterval(load, 15000);
    return () => window.clearInterval(t);
  }, [version]);

  const openNotes = async () => {
    setOpen((o) => !o);
    if (!open && unread) {
      await api('/notifications/read', { body: {} }).catch(() => {});
      setUnread(0);
    }
  };

  return (
    <div className="shell">
      <aside className="side">
        <div className="logo"><span className="logo-mark">◆</span> ClearKarat</div>
        <div className="side-biz">{me.business_name ?? me.name}</div>
        <nav>
          {NAV.filter((n) => !n.jewellerOnly || me.role === 'jeweller').map((n) => (
            <NavLink key={n.to} to={n.to} end={n.to === '/'} className={({ isActive }) => `nav ${isActive ? 'nav-on' : ''}`}>
              <span className="nav-icon">{n.icon}</span>{n.label}
            </NavLink>
          ))}
        </nav>
        <div className="side-foot">
          <div className="side-user">{me.name}<span>{me.role === 'jeweller' ? 'Jeweller' : 'Karigar'} · {me.phone}</span></div>
          <button className="link" onClick={logout}>Sign out</button>
        </div>
      </aside>
      <div className="main">
        <header className="top">
          <div className="top-spacer" />
          <div className="bell-wrap">
            <button className="icon-btn bell" onClick={openNotes} aria-label={`Notifications, ${unread} unread`}>
              🔔{unread > 0 && <span className="badge">{unread}</span>}
            </button>
            {open && (
              <div className="notes">
                {notes.length === 0 ? <div className="empty">No notifications yet.</div> : notes.slice(0, 12).map((n) => (
                  <button key={n.id} className={`note ${n.read ? '' : 'note-new'}`} onClick={() => {
                    const id = Number(n.data.transaction_id);
                    if (id) { openTx(id); setOpen(false); }
                  }}>
                    <strong>{n.title}</strong>
                    <span>{n.body}</span>
                    <time>{dateTime(n.created_at)}</time>
                  </button>
                ))}
              </div>
            )}
          </div>
          <button className="btn" onClick={() => newEntry()}>+ New gold entry</button>
        </header>
        <main className="content">{children}</main>
      </div>
    </div>
  );
}
