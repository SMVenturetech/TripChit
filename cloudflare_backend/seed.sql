-- Sample seed data for local testing (2 grouped trips: Goa Trip locked, Mumbai Trip planning/locked)
INSERT OR IGNORE INTO users (id, email, name, phone, upi_id, avatar_color) VALUES
  ('usr_sanoj', 'sanoj@smventuretech.com', 'Sanoj M', '919876543210', 'sanoj@okaxis', '#10B981'),
  ('usr_arjun', 'arjun@example.com', 'Arjun K', '919876543211', 'arjun@okicici', '#0EA5E9'),
  ('usr_meera', 'meera@example.com', 'Meera R', '919876543212', 'meera@ybl', '#8B5CF6'),
  ('usr_kabir', 'kabir@example.com', 'Kabir S', '919876543213', 'kabir@paytm', '#F59E0B');

INSERT OR IGNORE INTO chits (
  id, name, destination, invite_code, monthly_amount, total_months, planned_members, plan_locked,
  start_year_month, due_day, grace_days, late_fee_type, late_fee_amount,
  dropout_refund_policy, dropout_deduction_percent, dropout_fixed_penalty,
  required_approvals, upi_id, upi_name, deal_id, deal_title, created_by
) VALUES
(
  'chit_goa27',
  'Goa Trip',
  'Goa & Gokarna',
  'GOA2027',
  3000,
  13,
  6,
  1,
  '2026-09',
  5,
  5,
  'FIXED',
  150,
  'PERCENT_DEDUCTION',
  15,
  500,
  2,
  'tripchit.goa@okaxis',
  'Goa Trip Pool',
  'smv-goa-villa-01',
  'Palolem Beachfront Villa & Yacht Retreat',
  'usr_sanoj'
),
(
  'chit_mumbai27',
  'Mumbai Trip',
  'Mumbai & Alibaug',
  'MUM2027',
  2500,
  10,
  4,
  1,
  '2026-09',
  5,
  5,
  'FIXED',
  100,
  'PERCENT_DEDUCTION',
  10,
  300,
  2,
  'tripchit.mum@okaxis',
  'Mumbai Trip Pool',
  'smv-mumbai-stay-02',
  'South Mumbai & Alibaug Coastal Weekend',
  'usr_sanoj'
);

INSERT OR IGNORE INTO chit_members (id, chit_id, user_id, role, status, joined_month_index) VALUES
  ('mem_1', 'chit_goa27', 'usr_sanoj', 'ADMIN', 'ACTIVE', 1),
  ('mem_2', 'chit_goa27', 'usr_arjun', 'ADMIN', 'ACTIVE', 1),
  ('mem_3', 'chit_goa27', 'usr_meera', 'ADMIN', 'ACTIVE', 1),
  ('mem_4', 'chit_goa27', 'usr_kabir', 'MEMBER', 'ACTIVE', 1),
  ('mem_5', 'chit_mumbai27', 'usr_sanoj', 'ADMIN', 'ACTIVE', 1),
  ('mem_6', 'chit_mumbai27', 'usr_arjun', 'ADMIN', 'ACTIVE', 1),
  ('mem_7', 'chit_mumbai27', 'usr_kabir', 'MEMBER', 'ACTIVE', 1);
