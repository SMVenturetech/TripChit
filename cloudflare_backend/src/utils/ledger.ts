import { ChitRow } from '../types';

export interface PotLedgerSummary {
  totalCollected: number;
  partyFund: number;
  spent: number;
  refunded: number;
  available: number;
  targetPot: number;
  progressPercent: number;
  milestones: Array<{
    percent: number;
    title: string;
    unlocked: boolean;
    targetAmount: number;
  }>;
}

const MILESTONE_LABELS: Array<{ percent: number; title: string }> = [
  { percent: 25, title: 'Dates & Destination Lock' },
  { percent: 50, title: 'Flight / Train Booking Window' },
  { percent: 75, title: 'Stay & Villa Deposit' },
  { percent: 100, title: 'Full Trip Ready + Party Fund Bonus' },
];

export function computeMonthIndexDate(startYearMonth: string, monthIndex: number, day: number): Date {
  const [yStr, mStr] = startYearMonth.split('-');
  const startYear = Number(yStr) || new Date().getUTCFullYear();
  const startMonth = (Number(mStr) || 1) - 1; // 0-based
  const target = new Date(Date.UTC(startYear, startMonth + (monthIndex - 1), day, 23, 59, 59));
  return target;
}

export function getCurrentChitMonthIndex(startYearMonth: string, totalMonths: number, now = new Date()): number {
  const [yStr, mStr] = startYearMonth.split('-');
  const startYear = Number(yStr) || now.getUTCFullYear();
  const startMonth = (Number(mStr) || 1) - 1;
  const diff = (now.getUTCFullYear() - startYear) * 12 + (now.getUTCMonth() - startMonth) + 1;
  return Math.max(1, Math.min(totalMonths, diff));
}

export function calculateLateFee(chit: ChitRow, monthIndex: number, referenceDate = new Date()): {
  isPastGrace: boolean;
  lateFee: number;
  graceEndDateIso: string;
} {
  const dueDate = computeMonthIndexDate(chit.start_year_month, monthIndex, chit.due_day);
  const graceEnd = new Date(dueDate.getTime() + chit.grace_days * 24 * 60 * 60 * 1000);
  const isPastGrace = referenceDate.getTime() > graceEnd.getTime();
  if (!isPastGrace || chit.late_fee_amount <= 0) {
    return { isPastGrace, lateFee: 0, graceEndDateIso: graceEnd.toISOString() };
  }
  const lateFee =
    chit.late_fee_type === 'PERCENT'
      ? Math.round((chit.monthly_amount * chit.late_fee_amount) / 100)
      : Math.round(chit.late_fee_amount);
  return { isPastGrace, lateFee, graceEndDateIso: graceEnd.toISOString() };
}

export function calculateDropoutRefund(
  chit: ChitRow,
  totalPrincipalPaid: number,
): { refundAmount: number; forfeitedToPartyFund: number } {
  if (totalPrincipalPaid <= 0) {
    return { refundAmount: 0, forfeitedToPartyFund: 0 };
  }
  switch (chit.dropout_refund_policy) {
    case 'FULL_REFUND':
      return { refundAmount: totalPrincipalPaid, forfeitedToPartyFund: 0 };
    case 'FORFEIT_TO_POT':
      return { refundAmount: 0, forfeitedToPartyFund: totalPrincipalPaid };
    case 'FIXED_PENALTY': {
      const forfeit = Math.min(totalPrincipalPaid, chit.dropout_fixed_penalty);
      return {
        refundAmount: Math.max(0, totalPrincipalPaid - forfeit),
        forfeitedToPartyFund: forfeit,
      };
    }
    case 'PERCENT_DEDUCTION':
    default: {
      const forfeit = Math.round((totalPrincipalPaid * chit.dropout_deduction_percent) / 100);
      return {
        refundAmount: Math.max(0, totalPrincipalPaid - forfeit),
        forfeitedToPartyFund: forfeit,
      };
    }
  }
}

export async function computeChitPotLedger(
  db: D1Database,
  chit: ChitRow,
  activeMemberCount: number,
): Promise<PotLedgerSummary> {
  const rows = await db
    .prepare(
      `SELECT entry_type, direction, bucket, COALESCE(SUM(amount), 0) AS total
       FROM ledger_entries
       WHERE chit_id = ?
       GROUP BY entry_type, direction, bucket`,
    )
    .bind(chit.id)
    .all<{ entry_type: string; direction: string; bucket: string; total: number }>();

  let totalCollected = 0;
  let partyFundIn = 0;
  let partyFundOut = 0;
  let potSpent = 0;
  let refunded = 0;

  for (const r of rows.results) {
    if (r.bucket === 'POT' && r.entry_type === 'CONTRIBUTION' && r.direction === 'IN') {
      totalCollected += r.total;
    } else if (r.bucket === 'PARTY_FUND' && r.direction === 'IN') {
      partyFundIn += r.total;
    } else if (r.bucket === 'PARTY_FUND' && r.direction === 'OUT') {
      partyFundOut += r.total;
    } else if (r.bucket === 'POT' && r.entry_type === 'WITHDRAWAL' && r.direction === 'OUT') {
      potSpent += r.total;
    } else if (r.bucket === 'POT' && r.entry_type === 'DROPOUT_REFUND' && r.direction === 'OUT') {
      refunded += r.total;
    }
  }

  const partyFund = Math.max(0, partyFundIn - partyFundOut);
  const spent = potSpent + partyFundOut;
  const available = Math.max(0, totalCollected - potSpent - refunded + partyFund);
  const targetPot = Math.max(1, activeMemberCount) * chit.monthly_amount * chit.total_months;
  const progressPercent = Math.min(100, Math.round((totalCollected / targetPot) * 1000) / 10);

  return {
    totalCollected,
    partyFund,
    spent,
    refunded,
    available,
    targetPot,
    progressPercent,
    milestones: MILESTONE_LABELS.map((m) => ({
      percent: m.percent,
      title: m.title,
      unlocked: progressPercent >= m.percent,
      targetAmount: Math.round((targetPot * m.percent) / 100),
    })),
  };
}
