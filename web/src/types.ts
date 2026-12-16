export type Role = 'jeweller' | 'karigar';

export interface UserSummary {
  id: number;
  name: string;
  name_local: string | null;
  role: Role;
  business_name: string | null;
  phone: string;
  city: string | null;
}

export interface Me extends UserSummary {
  language: 'en' | 'hi' | 'mr';
  profile_public: boolean;
}

export type TxStatus = 'draft' | 'pending' | 'approved' | 'rejected';
export type TxType = 'issue' | 'return' | 'reversal';

export interface Amendment {
  id: number;
  transaction_id: number;
  transaction_code: string;
  requested_by: UserSummary;
  reason: string;
  proposed: { gross_weight_g?: number; purity?: number; wastage_g?: number; notes?: string };
  current: { gross_weight_g: number; purity_fineness: number; wastage_g: number; notes: string | null } | null;
  status: 'pending' | 'approved' | 'rejected';
  rejection_reason: string | null;
  can_respond: boolean;
  created_at: string;
}

export interface Transaction {
  id: number;
  code: string;
  type: TxType;
  status: TxStatus;
  jeweller: UserSummary;
  karigar: UserSummary;
  job: { id: number; code: string; item_description: string; customer_name: string; agreed_wastage_percent: number } | null;
  gross_weight_g: number;
  purity_fineness: number;
  purity_label: string;
  fine_weight_g: number;
  wastage_g: number;
  allowed_wastage_g: number;
  wastage_exceeds_agreement: boolean;
  balance_effect_g: number;
  notes: string | null;
  source: string;
  created_by: number;
  created_by_role: Role;
  approver_id: number;
  approved_by: number | null;
  approved_at: string | null;
  rejected_reason: string | null;
  sequence: number | null;
  prev_hash: string | null;
  entry_hash: string | null;
  qr_payload: string;
  reverses_id: number | null;
  amends_id: number | null;
  superseded_by_id: number | null;
  pending_amendment: Amendment | null;
  can: { approve: boolean; reject: boolean; edit: boolean; submit: boolean; delete: boolean; withdraw: boolean; amend: boolean };
  created_at: string;
}

export type RiskLevel = 'done' | 'on_track' | 'medium' | 'high' | 'overdue';

export interface Job {
  id: number;
  code: string;
  customer_name: string;
  customer_phone: string | null;
  item_description: string;
  occasion: string | null;
  due_date: string | null;
  agreed_wastage_percent: number;
  expected_weight_g: number | null;
  status: 'open' | 'completed' | 'cancelled';
  jeweller: UserSummary;
  karigar: UserSummary;
  risk: { level: RiskLevel; days_left: number | null; progress: number; reason: string; issued_g?: number; returned_g?: number };
}

export interface Partner extends UserSummary {
  balance_g: number;
  default_wastage_percent: number;
  open_jobs: number;
  pending_entries: number;
  last_activity_at: string | null;
}

export interface Dashboard {
  role: Role;
  gold_outstanding_g: number;
  month: { issued_fine_g: number; returned_fine_g: number; wastage_g: number; wastage_alerts: number };
  pending: { needs_my_approval: number; waiting_for_partner: number; amendments_for_me: number };
  partners: (UserSummary & { balance_g: number; open_jobs: number })[];
  open_jobs: number;
  jobs_at_risk: Job[];
  recent: Transaction[];
}

export interface ChainResult {
  valid: boolean;
  checked: number;
  broken_at: number | null;
  reason: string | null;
  entries: number;
  head_hash: string | null;
  broken_code: string | null;
}

export interface ReconRow {
  partner: UserSummary;
  month: string;
  opening_g: number;
  issued_g: number;
  returned_g: number;
  wastage_g: number;
  allowed_wastage_g: number;
  excess_wastage_g: number;
  adjustments_g: number;
  closing_g: number;
  proposal: { action: 'karigar_returns' | 'jeweller_credits' | 'settled'; amount_g: number; notes: string[] };
  chain: ChainResult;
  entries: { id: number; code: string; type: TxType; approved_at: string; gross_g: number; fineness: number; fine_g: number; wastage_g: number; balance_effect_g: number; corrected: boolean }[];
}

export interface TrustProfile {
  karigar: UserSummary & { member_since: string; profile_public: boolean };
  jewellers_worked_with: number;
  verified_entries: number;
  gold_handled_g: number;
  gold_returned_g: number;
  average_wastage_percent: number | null;
  returns_within_agreed_wastage_percent: number | null;
  jobs_completed: number;
  on_time_delivery_percent: number | null;
  corrections: number;
  note: string;
}

export interface Draft {
  type: 'issue' | 'return' | null;
  karigar_id: number | null;
  karigar_name: string | null;
  karigar_candidates: { id: number; name: string }[];
  gross_weight_g: number | null;
  purity_fineness: number | null;
  wastage_g: number | null;
  confidence: number;
  missing: string[];
  raw_text: string;
  suggested_job: { id: number; code: string; item_description: string; open_jobs: number } | null;
}

export interface AppNotification {
  id: number;
  title: string;
  body: string;
  data: Record<string, unknown>;
  read: boolean;
  created_at: string;
}
