export const g = (n: number | null | undefined, digits = 3) =>
  n === null || n === undefined ? '-' : `${n.toLocaleString('en-IN', { minimumFractionDigits: digits, maximumFractionDigits: digits })} g`;

export const date = (iso: string | null | undefined) =>
  iso ? new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' }) : '-';

export const dateTime = (iso: string | null | undefined) =>
  iso
    ? new Date(iso).toLocaleString('en-IN', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' })
    : '-';

export const shortHash = (h: string | null) => (h ? `${h.slice(0, 10)}…${h.slice(-6)}` : '-');

export const typeLabel: Record<string, string> = { issue: 'Issue', return: 'Return', reversal: 'Reversal' };

export const riskLabel: Record<string, string> = {
  overdue: 'Overdue',
  high: 'At risk',
  medium: 'Watch',
  on_track: 'On track',
  done: 'Done',
};

export const PURITIES = [
  { value: 999, label: '24K (999)' },
  { value: 916, label: '22K (916)' },
  { value: 875, label: '21K (875)' },
  { value: 750, label: '18K (750)' },
  { value: 585, label: '14K (585)' },
];

export const fineOf = (grossG: number, fineness: number) => Math.round(grossG * 1000 * fineness / 1000) / 1000;
