import { QRCodeSVG } from 'qrcode.react';
import type { Transaction } from '../types';
import { dateTime, g, shortHash } from '../format';

/** Printable gold challan. The QR links the physical packet to its ledger entry. */
export function QrChallan({ tx }: { tx: Transaction }) {
  return (
    <div className="challan" id="challan">
      <div className="challan-head">
        <div>
          <div className="challan-brand">ClearKarat · Gold challan</div>
          <div className="challan-biz">{tx.jeweller.business_name ?? tx.jeweller.name}</div>
        </div>
        <div className="challan-code">{tx.code}</div>
      </div>
      <div className="challan-body">
        <QRCodeSVG value={tx.qr_payload} size={148} level="M" marginSize={1} />
        <dl className="challan-dl">
          <dt>Type</dt><dd>{tx.type === 'issue' ? 'Gold issued to karigar' : tx.type === 'return' ? 'Work returned to jeweller' : 'Reversal'}</dd>
          <dt>Karigar</dt><dd>{tx.karigar.name}{tx.karigar.name_local ? ` · ${tx.karigar.name_local}` : ''}</dd>
          <dt>Gross weight</dt><dd className="num">{g(tx.gross_weight_g)}</dd>
          <dt>Purity</dt><dd>{tx.purity_label}</dd>
          <dt>Fine gold</dt><dd className="num">{g(tx.fine_weight_g)}</dd>
          {tx.type === 'return' && <><dt>Wastage</dt><dd className="num">{g(tx.wastage_g)}</dd></>}
          {tx.job && <><dt>Order</dt><dd>{tx.job.code} · {tx.job.item_description}</dd></>}
          <dt>Recorded</dt><dd>{dateTime(tx.created_at)}</dd>
        </dl>
      </div>
      <div className="challan-foot">
        {tx.status === 'approved'
          ? <>Approved by both parties · entry #{tx.sequence} · hash {shortHash(tx.entry_hash)}</>
          : <>Scan with the ClearKarat app to {tx.status === 'pending' ? 'approve' : 'view'} this entry.</>}
      </div>
    </div>
  );
}
