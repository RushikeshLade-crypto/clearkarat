import { useEffect, type ReactNode } from 'react';
import type { RiskLevel, TxStatus } from '../types';
import { riskLabel } from '../format';

export function Modal({ title, onClose, children, wide }: { title: string; onClose: () => void; children: ReactNode; wide?: boolean }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);
  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className={`modal ${wide ? 'modal-wide' : ''}`} role="dialog" aria-label={title}>
        <header className="modal-head">
          <h2>{title}</h2>
          <button className="icon-btn" onClick={onClose} aria-label="Close">✕</button>
        </header>
        <div className="modal-body">{children}</div>
      </div>
    </div>
  );
}

const STATUS_ICON: Record<TxStatus, string> = { draft: '✎', pending: '◷', approved: '✓', rejected: '✕' };
const STATUS_TEXT: Record<TxStatus, string> = { draft: 'Draft', pending: 'Awaiting approval', approved: 'Approved', rejected: 'Rejected' };

export function StatusChip({ status, superseded }: { status: TxStatus; superseded?: boolean }) {
  if (superseded) return <span className="chip chip-muted">↺ Corrected</span>;
  return <span className={`chip chip-${status}`}>{STATUS_ICON[status]} {STATUS_TEXT[status]}</span>;
}

const RISK_ICON: Record<RiskLevel, string> = { overdue: '!', high: '▲', medium: '●', on_track: '✓', done: '✓' };

export function RiskChip({ level }: { level: RiskLevel }) {
  return <span className={`chip risk-${level}`}>{RISK_ICON[level]} {riskLabel[level]}</span>;
}

export function TypeBadge({ type }: { type: string }) {
  const arrow = type === 'issue' ? '→' : type === 'return' ? '←' : '↺';
  return <span className={`type type-${type}`}>{arrow} {type === 'issue' ? 'Issue' : type === 'return' ? 'Return' : 'Reversal'}</span>;
}

export function ErrorBox({ error }: { error: string | null }) {
  if (!error) return null;
  return <div className="error-box" role="alert">{error}</div>;
}

export function Empty({ children }: { children: ReactNode }) {
  return <div className="empty">{children}</div>;
}

export function Loading() {
  return <div className="loading">Loading…</div>;
}

export function Field({ label, hint, children }: { label: string; hint?: ReactNode; children: ReactNode }) {
  return (
    <label className="field">
      <span className="field-label">{label}</span>
      {children}
      {hint && <span className="field-hint">{hint}</span>}
    </label>
  );
}
