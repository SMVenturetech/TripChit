export interface AppBindings {
  DB: D1Database;
  APP_NAME: string;
  FROM_EMAIL: string;
  DEALS_SOURCE_URL: string;
  TRAVELPAYOUTS_MARKER?: string;
  TRAVELPAYOUTS_TOKEN?: string;
  ALLOW_DEV_OTP_ECHO?: string;
  JWT_SECRET?: string;
  RESEND_API_KEY?: string;
  FCM_SERVER_KEY?: string;
  FCM_PROJECT_ID?: string;
  FCM_BEARER_TOKEN?: string;
}

export interface AuthUser {
  id: string;
  email: string;
  name: string;
  phone: string;
  upi_id: string;
  avatar_color: string;
}

export interface ChitRow {
  id: string;
  name: string;
  destination: string;
  invite_code: string;
  monthly_amount: number;
  total_months: number;
  planned_members: number;
  plan_locked: number;
  start_year_month: string;
  due_day: number;
  grace_days: number;
  late_fee_type: 'FIXED' | 'PERCENT';
  late_fee_amount: number;
  dropout_refund_policy: 'PERCENT_DEDUCTION' | 'FIXED_PENALTY' | 'FORFEIT_TO_POT' | 'FULL_REFUND';
  dropout_deduction_percent: number;
  dropout_fixed_penalty: number;
  required_approvals: number;
  upi_id: string;
  upi_name: string;
  deal_id: string;
  deal_title: string;
  status: 'ACTIVE' | 'COMPLETED' | 'ARCHIVED';
  created_by: string;
  created_at: string;
}

export interface AppVariables {
  user: AuthUser;
}
