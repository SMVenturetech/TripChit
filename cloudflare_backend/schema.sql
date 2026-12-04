-- TripChit D1 Database Schema

PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  phone TEXT DEFAULT '',
  upi_id TEXT DEFAULT '',
  password_hash TEXT NOT NULL DEFAULT '',
  avatar_color TEXT NOT NULL DEFAULT '#10B981',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS otp_codes (
  id TEXT PRIMARY KEY,
  email TEXT NOT NULL,
  code_hash TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  used INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_otp_email ON otp_codes(email, used, expires_at);

CREATE TABLE IF NOT EXISTS device_tokens (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token TEXT NOT NULL,
  platform TEXT NOT NULL DEFAULT 'android',
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(user_id, token)
);

CREATE TABLE IF NOT EXISTS chits (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  destination TEXT NOT NULL DEFAULT '',
  invite_code TEXT NOT NULL UNIQUE,
  monthly_amount INTEGER NOT NULL CHECK (monthly_amount > 0),
  total_months INTEGER NOT NULL DEFAULT 13 CHECK (total_months >= 1 AND total_months <= 60),
  planned_members INTEGER NOT NULL DEFAULT 6 CHECK (planned_members >= 1),
  plan_locked INTEGER NOT NULL DEFAULT 0,
  start_year_month TEXT NOT NULL, -- YYYY-MM
  due_day INTEGER NOT NULL DEFAULT 5 CHECK (due_day >= 1 AND due_day <= 28),
  grace_days INTEGER NOT NULL DEFAULT 5 CHECK (grace_days >= 0 AND grace_days <= 25),
  late_fee_type TEXT NOT NULL DEFAULT 'FIXED' CHECK (late_fee_type IN ('FIXED', 'PERCENT')),
  late_fee_amount REAL NOT NULL DEFAULT 100 CHECK (late_fee_amount >= 0),
  dropout_refund_policy TEXT NOT NULL DEFAULT 'PERCENT_DEDUCTION'
    CHECK (dropout_refund_policy IN ('PERCENT_DEDUCTION', 'FIXED_PENALTY', 'FORFEIT_TO_POT', 'FULL_REFUND')),
  dropout_deduction_percent REAL NOT NULL DEFAULT 15 CHECK (dropout_deduction_percent >= 0 AND dropout_deduction_percent <= 100),
  dropout_fixed_penalty INTEGER NOT NULL DEFAULT 500 CHECK (dropout_fixed_penalty >= 0),
  required_approvals INTEGER NOT NULL DEFAULT 2 CHECK (required_approvals >= 1),
  upi_id TEXT NOT NULL,
  upi_name TEXT NOT NULL,
  deal_id TEXT DEFAULT '',
  deal_title TEXT DEFAULT '',
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'COMPLETED', 'ARCHIVED')),
  created_by TEXT NOT NULL REFERENCES users(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS chit_members (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role TEXT NOT NULL DEFAULT 'MEMBER' CHECK (role IN ('ADMIN', 'MEMBER')),
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'DROPPED')),
  joined_month_index INTEGER NOT NULL DEFAULT 1,
  joined_at TEXT NOT NULL DEFAULT (datetime('now')),
  dropped_at TEXT,
  refund_amount REAL NOT NULL DEFAULT 0,
  forfeited_amount REAL NOT NULL DEFAULT 0,
  UNIQUE(chit_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_chit_members_chit ON chit_members(chit_id, status);

CREATE TABLE IF NOT EXISTS contributions (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  month_index INTEGER NOT NULL CHECK (month_index >= 1),
  base_amount REAL NOT NULL,
  late_fee_amount REAL NOT NULL DEFAULT 0,
  total_amount REAL NOT NULL,
  utr_number TEXT NOT NULL DEFAULT '',
  screenshot_data TEXT NOT NULL DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  is_upfront INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'PENDING_VERIFY' CHECK (status IN ('PENDING_VERIFY', 'PAID', 'REJECTED')),
  rejection_reason TEXT NOT NULL DEFAULT '',
  submitted_at TEXT NOT NULL DEFAULT (datetime('now')),
  verified_by TEXT REFERENCES users(id),
  verified_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_contributions_chit_month ON contributions(chit_id, month_index, status);
CREATE INDEX IF NOT EXISTS idx_contributions_user ON contributions(chit_id, user_id, month_index);

CREATE TABLE IF NOT EXISTS ledger_entries (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  entry_type TEXT NOT NULL CHECK (
    entry_type IN ('CONTRIBUTION', 'LATE_FEE', 'WITHDRAWAL', 'PARTY_SPEND', 'DROPOUT_REFUND', 'DROPOUT_FORFEIT', 'BONUS')
  ),
  amount REAL NOT NULL CHECK (amount >= 0),
  direction TEXT NOT NULL CHECK (direction IN ('IN', 'OUT')),
  bucket TEXT NOT NULL CHECK (bucket IN ('POT', 'PARTY_FUND')),
  reference_id TEXT DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  created_by TEXT REFERENCES users(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_ledger_chit ON ledger_entries(chit_id, created_at);

CREATE TABLE IF NOT EXISTS withdrawals (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  requested_by TEXT NOT NULL REFERENCES users(id),
  title TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Stay',
  vendor_upi TEXT NOT NULL DEFAULT '',
  amount REAL NOT NULL CHECK (amount > 0),
  use_party_fund INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
  required_approvals INTEGER NOT NULL DEFAULT 2,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  resolved_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_withdrawals_chit ON withdrawals(chit_id, status);

CREATE TABLE IF NOT EXISTS withdrawal_approvals (
  id TEXT PRIMARY KEY,
  withdrawal_id TEXT NOT NULL REFERENCES withdrawals(id) ON DELETE CASCADE,
  admin_user_id TEXT NOT NULL REFERENCES users(id),
  decision TEXT NOT NULL CHECK (decision IN ('APPROVE', 'REJECT')),
  comment TEXT NOT NULL DEFAULT '',
  decided_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(withdrawal_id, admin_user_id)
);

CREATE TABLE IF NOT EXISTS polls (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  created_by TEXT NOT NULL REFERENCES users(id),
  question TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Destination',
  allow_multiple INTEGER NOT NULL DEFAULT 0,
  closes_at TEXT,
  is_closed INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS poll_options (
  id TEXT PRIMARY KEY,
  poll_id TEXT NOT NULL REFERENCES polls(id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  deal_url TEXT DEFAULT ''
);

CREATE TABLE IF NOT EXISTS poll_votes (
  id TEXT PRIMARY KEY,
  poll_id TEXT NOT NULL REFERENCES polls(id) ON DELETE CASCADE,
  option_id TEXT NOT NULL REFERENCES poll_options(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  voted_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(poll_id, option_id, user_id)
);

CREATE TABLE IF NOT EXISTS plan_polls (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  created_by TEXT NOT NULL REFERENCES users(id),
  planned_members INTEGER NOT NULL,
  total_months INTEGER NOT NULL,
  monthly_amount INTEGER NOT NULL,
  start_year_month TEXT NOT NULL,
  question TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'LOCKED')),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  locked_at TEXT
);

CREATE TABLE IF NOT EXISTS plan_poll_votes (
  id TEXT PRIMARY KEY,
  poll_id TEXT NOT NULL REFERENCES plan_polls(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  vote TEXT NOT NULL CHECK (vote IN ('APPROVE', 'CHANGE_REQUESTED')),
  note TEXT NOT NULL DEFAULT '',
  voted_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(poll_id, user_id)
);

CREATE TABLE IF NOT EXISTS reminder_logs (
  id TEXT PRIMARY KEY,
  chit_id TEXT NOT NULL REFERENCES chits(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  month_index INTEGER NOT NULL,
  channel TEXT NOT NULL CHECK (channel IN ('EMAIL', 'FCM', 'WHATSAPP')),
  status TEXT NOT NULL DEFAULT 'SENT',
  detail TEXT DEFAULT '',
  sent_at TEXT NOT NULL DEFAULT (datetime('now'))
);
