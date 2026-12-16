import { useApp } from '../context';
import { date, g } from '../format';
import type { Transaction } from '../types';
import { Empty, StatusChip, TypeBadge } from './ui';

export function TxTable({ rows, empty = 'No entries yet.' }: { rows: Transaction[]; empty?: string }) {
  const { me, openTx } = useApp();
  if (rows.length === 0) return <Empty>{empty}</Empty>;
  const partnerName = (t: Transaction) => (me.role === 'jeweller' ? t.karigar.name : t.jeweller.business_name ?? t.jeweller.name);
  return (
    <div className="table-wrap">
      <table className="table">
        <thead>
          <tr>
            <th>Entry</th>
            <th>Type</th>
            <th>{me.role === 'jeweller' ? 'Karigar' : 'Jeweller'}</th>
            <th>Order</th>
            <th className="r">Gross</th>
            <th>Purity</th>
            <th className="r">Fine gold</th>
            <th>Status</th>
            <th>Date</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((t) => (
            <tr key={t.id} onClick={() => openTx(t.id)} className={`clickable ${t.superseded_by_id ? 'row-muted' : ''} ${t.can.approve || t.pending_amendment?.can_respond ? 'row-action' : ''}`}>
              <td className="mono">{t.code}</td>
              <td><TypeBadge type={t.type} /></td>
              <td>{partnerName(t)}</td>
              <td className="muted">{t.job ? t.job.code : '-'}</td>
              <td className="r num">{g(t.gross_weight_g)}</td>
              <td>{t.purity_label}</td>
              <td className="r num">
                {g(t.fine_weight_g)}
                {t.wastage_exceeds_agreement && <span className="flag" title="Wastage above agreement"> ▲</span>}
              </td>
              <td>
                <StatusChip status={t.status} superseded={!!t.superseded_by_id} />
                {t.can.approve && <span className="you"> · your turn</span>}
                {t.pending_amendment && <span className="you"> · correction</span>}
              </td>
              <td className="muted">{date(t.approved_at ?? t.created_at)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
