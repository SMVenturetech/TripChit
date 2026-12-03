import { Hono } from 'hono';
import { AppBindings, AppVariables, ChitRow } from '../types';
import { requireAuth } from '../utils/auth';
import { generateInviteCode } from '../utils/crypto';
import {
  calculateDropoutRefund,
  calculateLateFee,
  computeChitPotLedger,
  getCurrentChitMonthIndex,
} from '../utils/ledger';

export const chitRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

chitRoutes.use('*', requireAuth);

const AVATAR_COLORS = ['#10B981', '#0EA5E9', '#8B5CF6', '#F59E0B', '#EC4899', '#14B8A6'];

async function ensureUserAndAddMember(
  db: D1Database,
  chitId: string,
  rawEmail: string,
  name?: string,
  phone?: string,
  joinedMonthIndex = 1,
): Promise<{ userId: string; email: string }> {
  const email = rawEmail.trim().toLowerCase();
  let target = await db
    .prepare('SELECT id, email FROM users WHERE email = ?')
    .bind(email)
    .first<{ id: string; email: string }>();

  if (!target) {
    const userId = `usr_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
    const fallbackName = (name ?? '').trim() || email.split('@')[0];
    const color = AVATAR_COLORS[Math.floor(Math.random() * AVATAR_COLORS.length)];
    await db
      .prepare('INSERT INTO users (id, email, name, phone, avatar_color) VALUES (?, ?, ?, ?, ?)')
      .bind(userId, email, fallbackName, (phone ?? '').trim(), color)
      .run();
    target = { id: userId, email };
  }

  const existing = await db
    .prepare('SELECT id, status FROM chit_members WHERE chit_id = ? AND user_id = ?')
    .bind(chitId, target.id)
    .first<{ id: string; status: string }>();

  if (!existing) {
    await db
      .prepare(
        `INSERT INTO chit_members (id, chit_id, user_id, role, status, joined_month_index) VALUES (?, ?, ?, 'MEMBER', 'ACTIVE', ?)`,
      )
      .bind(crypto.randomUUID(), chitId, target.id, joinedMonthIndex)
      .run();
  } else if (existing.status === 'DROPPED') {
    await db
      .prepare("UPDATE chit_members SET status = 'ACTIVE', dropped_at = NULL WHERE id = ?")
      .bind(existing.id)
      .run();
  }

  return { userId: target.id, email: target.email };
}

chitRoutes.get('/', async (c) => {
  const user = c.get('user');
  const rows = await c.env.DB.prepare(
    `SELECT ch.*, cm.role AS my_role, cm.status AS my_status
     FROM chits ch
     JOIN chit_members cm ON cm.chit_id = ch.id
     WHERE cm.user_id = ?
     ORDER BY ch.created_at DESC`,
  )
    .bind(user.id)
    .all<ChitRow & { my_role: string; my_status: string }>();

  let totalPastDues = 0;
  let currentPendingCount = 0;

  const enriched = await Promise.all(
    rows.results.map(async (chit) => {
      const countRow = await c.env.DB.prepare(
        "SELECT COUNT(*) AS cnt FROM chit_members WHERE chit_id = ? AND status = 'ACTIVE'",
      )
        .bind(chit.id)
        .first<{ cnt: number }>();
      const activeMembers = countRow?.cnt ?? 1;
      const ledger = await computeChitPotLedger(c.env.DB, chit, activeMembers);
      const currentMonth = getCurrentChitMonthIndex(chit.start_year_month, chit.total_months);

      const myContribs = await c.env.DB.prepare(
        "SELECT month_index, status FROM contributions WHERE chit_id = ? AND user_id = ? AND status IN ('PAID', 'PENDING_VERIFY')",
      )
        .bind(chit.id, user.id)
        .all<{ month_index: number; status: string }>();

      const paidOrPending = new Map<number, string>();
      for (const row of myContribs.results) {
        paidOrPending.set(row.month_index, row.status);
      }

      let myPastDuesCount = 0;
      for (let m = 1; m < currentMonth; m++) {
        if (!paidOrPending.has(m)) myPastDuesCount++;
      }
      const curStatus = paidOrPending.get(currentMonth) ?? 'DUE';
      if (chit.my_status === 'ACTIVE') {
        totalPastDues += myPastDuesCount;
        if (curStatus === 'DUE') currentPendingCount++;
      }

      return {
        ...chit,
        activeMembers,
        currentMonth,
        myPastDuesCount,
        myCurrentMonthStatus: curStatus,
        ledger,
      };
    }),
  );

  return c.json({
    duesSummary: {
      pastDuesCount: totalPastDues,
      currentPendingCount,
    },
    chits: enriched,
  });
});

chitRoutes.post('/', async (c) => {
  const user = c.get('user');
  const body = await c.req.json<{
    name?: string;
    destination?: string;
    monthlyAmount?: number;
    totalMonths?: number;
    plannedMembers?: number;
    planLocked?: boolean;
    startYearMonth?: string;
    dueDay?: number;
    graceDays?: number;
    lateFeeType?: 'FIXED' | 'PERCENT';
    lateFeeAmount?: number;
    dropoutRefundPolicy?: 'PERCENT_DEDUCTION' | 'FIXED_PENALTY' | 'FORFEIT_TO_POT' | 'FULL_REFUND';
    dropoutDeductionPercent?: number;
    dropoutFixedPenalty?: number;
    requiredApprovals?: number;
    upiId?: string;
    upiName?: string;
    dealId?: string;
    dealTitle?: string;
    memberEmails?: string[];
  }>();

  const name = (body.name ?? '').trim();
  const upiId = (body.upiId ?? '').trim() || user.upi_id || 'squadpool@upi';
  const monthlyAmount = Number(body.monthlyAmount ?? 3000);
  const totalMonths = Number(body.totalMonths ?? 13);
  const plannedMembers = Math.max(
    2,
    Number(body.plannedMembers ?? Math.max(2, (body.memberEmails?.length ?? 0) + 1)),
  );
  const planLocked = body.planLocked ? 1 : 0;

  if (!name || monthlyAmount <= 0 || totalMonths < 1 || totalMonths > 60) {
    return c.json(
      { error: 'Trip name, positive monthlyAmount, and totalMonths (1-60) are required' },
      400,
    );
  }

  const chitId = `chit_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
  const inviteCode = generateInviteCode('TRIP');
  const now = new Date();
  const defaultYm = `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, '0')}`;

  await c.env.DB.prepare(
    `INSERT INTO chits (
      id, name, destination, invite_code, monthly_amount, total_months, planned_members, plan_locked,
      start_year_month, due_day, grace_days, late_fee_type, late_fee_amount,
      dropout_refund_policy, dropout_deduction_percent, dropout_fixed_penalty,
      required_approvals, upi_id, upi_name, deal_id, deal_title, created_by
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      chitId,
      name,
      (body.destination ?? '').trim(),
      inviteCode,
      Math.round(monthlyAmount),
      totalMonths,
      plannedMembers,
      planLocked,
      (body.startYearMonth ?? defaultYm).trim(),
      Math.min(28, Math.max(1, Number(body.dueDay ?? 5))),
      Math.min(25, Math.max(0, Number(body.graceDays ?? 5))),
      body.lateFeeType === 'PERCENT' ? 'PERCENT' : 'FIXED',
      Math.max(0, Number(body.lateFeeAmount ?? 100)),
      body.dropoutRefundPolicy ?? 'PERCENT_DEDUCTION',
      Math.min(100, Math.max(0, Number(body.dropoutDeductionPercent ?? 15))),
      Math.max(0, Number(body.dropoutFixedPenalty ?? 500)),
      Math.max(1, Number(body.requiredApprovals ?? 1)),
      upiId,
      (body.upiName ?? name).trim(),
      (body.dealId ?? '').trim(),
      (body.dealTitle ?? '').trim(),
      user.id,
    )
    .run();

  await c.env.DB.prepare(
    `INSERT INTO chit_members (id, chit_id, user_id, role, status, joined_month_index) VALUES (?, ?, ?, 'ADMIN', 'ACTIVE', 1)`,
  )
    .bind(crypto.randomUUID(), chitId, user.id)
    .run();

  for (const rawEmail of body.memberEmails ?? []) {
    const clean = rawEmail.trim().toLowerCase();
    if (clean.includes('@') && clean !== user.email.toLowerCase()) {
      await ensureUserAndAddMember(c.env.DB, chitId, clean, undefined, undefined, 1);
    }
  }

  return c.json({ id: chitId, inviteCode, planLocked: planLocked === 1 }, 201);
});

chitRoutes.post('/:id/members', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const callerAdmin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!callerAdmin) {
    return c.json({ error: 'Only active admins can add members by email' }, 403);
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);

  const body = await c.req.json<{ email?: string; name?: string; phone?: string }>();
  const email = (body.email ?? '').trim().toLowerCase();
  if (!email || !email.includes('@')) {
    return c.json({ error: 'Valid email address is required' }, 400);
  }

  const joinedMonthIndex =
    chit.plan_locked === 1
      ? getCurrentChitMonthIndex(chit.start_year_month, chit.total_months)
      : 1;

  const added = await ensureUserAndAddMember(
    c.env.DB,
    chitId,
    email,
    body.name,
    body.phone,
    joinedMonthIndex,
  );
  return c.json({ ok: true, joinedMonthIndex, ...added }, 201);
});

chitRoutes.post('/join', async (c) => {
  const user = c.get('user');
  type JoinBody = { inviteCode?: string };
  const body = await c.req.json<JoinBody>().catch((): JoinBody => ({}));
  const inviteCode = (body.inviteCode ?? '').trim().toUpperCase();
  if (!inviteCode) {
    return c.json({ error: 'Invite code is required' }, 400);
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE UPPER(invite_code) = ?')
    .bind(inviteCode)
    .first<ChitRow>();

  if (!chit) {
    return c.json({ error: 'No TripChit found for that invite code' }, 404);
  }

  const existing = await c.env.DB.prepare(
    'SELECT id, status FROM chit_members WHERE chit_id = ? AND user_id = ?',
  )
    .bind(chit.id, user.id)
    .first<{ id: string; status: string }>();

  if (existing) {
    if (existing.status === 'DROPPED') {
      await c.env.DB.prepare(
        "UPDATE chit_members SET status = 'ACTIVE', dropped_at = NULL WHERE id = ?",
      )
        .bind(existing.id)
        .run();
    }
    return c.json({ chitId: chit.id, alreadyMember: true });
  }

  const joinedMonthIndex =
    chit.plan_locked === 1
      ? getCurrentChitMonthIndex(chit.start_year_month, chit.total_months)
      : 1;

  await c.env.DB.prepare(
    `INSERT INTO chit_members (id, chit_id, user_id, role, status, joined_month_index) VALUES (?, ?, ?, 'MEMBER', 'ACTIVE', ?)`,
  )
    .bind(crypto.randomUUID(), chit.id, user.id, joinedMonthIndex)
    .run();

  return c.json({ chitId: chit.id, joined: true, joinedMonthIndex });
});

chitRoutes.get('/:id', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const membership = await c.env.DB.prepare(
    'SELECT role, status FROM chit_members WHERE chit_id = ? AND user_id = ?',
  )
    .bind(chitId, user.id)
    .first<{ role: string; status: string }>();

  if (!membership) {
    return c.json({ error: 'Forbidden: you are not a member of this TripChit' }, 403);
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) {
    return c.json({ error: 'TripChit not found' }, 404);
  }

  const membersRes = await c.env.DB.prepare(
    `SELECT cm.*, u.name, u.email, u.phone, u.upi_id AS user_upi_id, u.avatar_color
     FROM chit_members cm
     JOIN users u ON u.id = cm.user_id
     WHERE cm.chit_id = ?
     ORDER BY cm.role ASC, cm.joined_at ASC`,
  )
    .bind(chitId)
    .all();

  const contributionsRes = await c.env.DB.prepare(
    `SELECT c.*, u.name AS member_name
     FROM contributions c
     JOIN users u ON u.id = c.user_id
     WHERE c.chit_id = ?
     ORDER BY c.month_index ASC, c.submitted_at DESC`,
  )
    .bind(chitId)
    .all();

  const ledgerEntriesRes = await c.env.DB.prepare(
    `SELECT le.*, u.name AS actor_name
     FROM ledger_entries le
     LEFT JOIN users u ON u.id = le.created_by
     WHERE le.chit_id = ?
     ORDER BY le.created_at DESC
     LIMIT 60`,
  )
    .bind(chitId)
    .all();

  const planPoll = await c.env.DB.prepare(
    `SELECT pp.*, u.name AS creator_name
     FROM plan_polls pp
     JOIN users u ON u.id = pp.created_by
     WHERE pp.chit_id = ?
     ORDER BY pp.created_at DESC
     LIMIT 1`,
  )
    .bind(chitId)
    .first<{
      id: string;
      chit_id: string;
      created_by: string;
      creator_name: string;
      planned_members: number;
      total_months: number;
      monthly_amount: number;
      start_year_month: string;
      question: string;
      status: string;
      created_at: string;
      locked_at: string | null;
    }>();

  let planPollVotes: Array<{ user_id: string; voter_name: string; vote: string; note: string }> = [];
  if (planPoll) {
    const votesRes = await c.env.DB.prepare(
      `SELECT pv.user_id, u.name AS voter_name, pv.vote, pv.note
       FROM plan_poll_votes pv
       JOIN users u ON u.id = pv.user_id
       WHERE pv.poll_id = ?`,
    )
      .bind(planPoll.id)
      .all<{ user_id: string; voter_name: string; vote: string; note: string }>();
    planPollVotes = votesRes.results;
  }

  const activeMembers = membersRes.results.filter((m) => m.status === 'ACTIVE').length;
  const adminCount = membersRes.results.filter(
    (m) => m.status === 'ACTIVE' && m.role === 'ADMIN',
  ).length;
  const ledger = await computeChitPotLedger(c.env.DB, chit, activeMembers);
  const currentMonth = getCurrentChitMonthIndex(chit.start_year_month, chit.total_months);
  const currentLateFeeInfo = calculateLateFee(chit, currentMonth);

  return c.json({
    chit,
    myRole: membership.role,
    myStatus: membership.status,
    activeMembers,
    adminCount,
    currentMonth,
    currentLateFeeInfo,
    ledger,
    planPoll: planPoll ? { ...planPoll, votes: planPollVotes } : null,
    members: membersRes.results,
    contributions: contributionsRes.results,
    ledgerEntries: ledgerEntriesRes.results,
  });
});

chitRoutes.patch('/:id/plan', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) return c.json({ error: 'Only active admins can edit the plan' }, 403);

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);
  if (chit.plan_locked === 1) {
    return c.json({ error: 'Plan is already locked and cannot be edited' }, 409);
  }

  const body = await c.req.json<{
    plannedMembers?: number;
    totalMonths?: number;
    monthlyAmount?: number;
    startYearMonth?: string;
    upiId?: string;
  }>();

  await c.env.DB.prepare(
    `UPDATE chits SET planned_members = ?, total_months = ?, monthly_amount = ?, start_year_month = ?, upi_id = ?
     WHERE id = ?`,
  )
    .bind(
      Math.max(2, Number(body.plannedMembers ?? chit.planned_members)),
      Math.min(60, Math.max(1, Number(body.totalMonths ?? chit.total_months))),
      Math.max(100, Math.round(Number(body.monthlyAmount ?? chit.monthly_amount))),
      body.startYearMonth?.trim() || chit.start_year_month,
      body.upiId?.trim() || chit.upi_id,
      chitId,
    )
    .run();

  return c.json({ ok: true });
});

chitRoutes.post('/:id/plan-poll', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) return c.json({ error: 'Only active admins can create the plan poll' }, 403);

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);
  if (chit.plan_locked === 1) {
    return c.json({ error: 'Plan is already locked' }, 409);
  }

  const body = await c.req.json<{
    plannedMembers?: number;
    totalMonths?: number;
    monthlyAmount?: number;
    startYearMonth?: string;
    question?: string;
  }>();

  const plannedMembers = Math.max(2, Number(body.plannedMembers ?? chit.planned_members));
  const totalMonths = Math.min(60, Math.max(1, Number(body.totalMonths ?? chit.total_months)));
  const monthlyAmount = Math.max(100, Math.round(Number(body.monthlyAmount ?? chit.monthly_amount)));
  const startYearMonth = body.startYearMonth?.trim() || chit.start_year_month;

  await c.env.DB.prepare(
    'UPDATE chits SET planned_members = ?, total_months = ?, monthly_amount = ?, start_year_month = ? WHERE id = ?',
  )
    .bind(plannedMembers, totalMonths, monthlyAmount, startYearMonth, chitId)
    .run();

  const pollId = `pp_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
  const question =
    body.question?.trim() ||
    `Let's fix this plan? ${plannedMembers} members • ${totalMonths} months • ₹${monthlyAmount}/mo starting ${startYearMonth}`;

  await c.env.DB.prepare(
    `INSERT INTO plan_polls (
      id, chit_id, created_by, planned_members, total_months, monthly_amount, start_year_month, question, status
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'OPEN')`,
  )
    .bind(pollId, chitId, user.id, plannedMembers, totalMonths, monthlyAmount, startYearMonth, question)
    .run();

  // Creator auto-approves the plan poll
  await c.env.DB.prepare(
    `INSERT INTO plan_poll_votes (id, poll_id, user_id, vote, note) VALUES (?, ?, ?, 'APPROVE', 'Creator approved')`,
  )
    .bind(crypto.randomUUID(), pollId, user.id)
    .run();

  return c.json({ id: pollId, question }, 201);
});

chitRoutes.post('/:id/plan-poll/vote', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const member = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!member) return c.json({ error: 'Forbidden' }, 403);

  const poll = await c.env.DB.prepare(
    "SELECT id, status FROM plan_polls WHERE chit_id = ? ORDER BY created_at DESC LIMIT 1",
  )
    .bind(chitId)
    .first<{ id: string; status: string }>();
  if (!poll) return c.json({ error: 'No plan poll found' }, 404);
  if (poll.status === 'LOCKED') return c.json({ error: 'Plan poll is already locked' }, 409);

  const body = await c.req.json<{ vote?: 'APPROVE' | 'CHANGE_REQUESTED'; note?: string }>();
  const vote = body.vote === 'CHANGE_REQUESTED' ? 'CHANGE_REQUESTED' : 'APPROVE';

  await c.env.DB.prepare(
    `INSERT INTO plan_poll_votes (id, poll_id, user_id, vote, note, voted_at)
     VALUES (?, ?, ?, ?, ?, datetime('now'))
     ON CONFLICT(poll_id, user_id) DO UPDATE SET
       vote = excluded.vote, note = excluded.note, voted_at = datetime('now')`,
  )
    .bind(crypto.randomUUID(), poll.id, user.id, vote, (body.note ?? '').trim())
    .run();

  return c.json({ ok: true, vote });
});

chitRoutes.post('/:id/lock-plan', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) return c.json({ error: 'Only active admins can lock the plan' }, 403);

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);
  if (chit.plan_locked === 1) return c.json({ ok: true, alreadyLocked: true });

  type LockPlanBody = {
    plannedMembers?: number;
    totalMonths?: number;
    monthlyAmount?: number;
    startYearMonth?: string;
  };
  const body = await c.req.json<LockPlanBody>().catch((): LockPlanBody => ({}));

  await c.env.DB.prepare(
    `UPDATE chits SET
      plan_locked = 1,
      planned_members = ?,
      total_months = ?,
      monthly_amount = ?,
      start_year_month = ?
     WHERE id = ?`,
  )
    .bind(
      Math.max(2, Number(body.plannedMembers ?? chit.planned_members)),
      Math.min(60, Math.max(1, Number(body.totalMonths ?? chit.total_months))),
      Math.max(100, Math.round(Number(body.monthlyAmount ?? chit.monthly_amount))),
      body.startYearMonth?.trim() || chit.start_year_month,
      chitId,
    )
    .run();

  await c.env.DB.prepare(
    "UPDATE plan_polls SET status = 'LOCKED', locked_at = datetime('now') WHERE chit_id = ? AND status = 'OPEN'",
  )
    .bind(chitId)
    .run();

  return c.json({ ok: true, planLocked: true });
});

chitRoutes.patch('/:id/rules', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) {
    return c.json({ error: 'Only active admins can update chit rules' }, 403);
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);

  const body = await c.req.json<{
    name?: string;
    destination?: string;
    totalMonths?: number;
    dueDay?: number;
    graceDays?: number;
    lateFeeType?: 'FIXED' | 'PERCENT';
    lateFeeAmount?: number;
    dropoutRefundPolicy?: 'PERCENT_DEDUCTION' | 'FIXED_PENALTY' | 'FORFEIT_TO_POT' | 'FULL_REFUND';
    dropoutDeductionPercent?: number;
    dropoutFixedPenalty?: number;
    requiredApprovals?: number;
    upiId?: string;
    upiName?: string;
    dealId?: string;
    dealTitle?: string;
  }>();

  await c.env.DB.prepare(
    `UPDATE chits SET
      name = ?, destination = ?, total_months = ?, due_day = ?, grace_days = ?,
      late_fee_type = ?, late_fee_amount = ?, dropout_refund_policy = ?,
      dropout_deduction_percent = ?, dropout_fixed_penalty = ?, required_approvals = ?,
      upi_id = ?, upi_name = ?, deal_id = ?, deal_title = ?
     WHERE id = ?`,
  )
    .bind(
      body.name?.trim() || chit.name,
      body.destination !== undefined ? body.destination.trim() : chit.destination,
      body.totalMonths ?? chit.total_months,
      body.dueDay ?? chit.due_day,
      body.graceDays ?? chit.grace_days,
      body.lateFeeType ?? chit.late_fee_type,
      body.lateFeeAmount ?? chit.late_fee_amount,
      body.dropoutRefundPolicy ?? chit.dropout_refund_policy,
      body.dropoutDeductionPercent ?? chit.dropout_deduction_percent,
      body.dropoutFixedPenalty ?? chit.dropout_fixed_penalty,
      Math.max(1, body.requiredApprovals ?? chit.required_approvals),
      body.upiId?.trim() || chit.upi_id,
      body.upiName?.trim() || chit.upi_name,
      body.dealId !== undefined ? body.dealId.trim() : chit.deal_id,
      body.dealTitle !== undefined ? body.dealTitle.trim() : chit.deal_title,
      chitId,
    )
    .run();

  return c.json({ ok: true });
});

chitRoutes.post('/:id/members/:targetUserId/role', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');
  const targetUserId = c.req.param('targetUserId');

  const callerAdmin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!callerAdmin) {
    return c.json({ error: 'Only admins can change member roles' }, 403);
  }

  const body = await c.req.json<{ role?: 'ADMIN' | 'MEMBER' }>();
  const nextRole = body.role === 'ADMIN' ? 'ADMIN' : 'MEMBER';

  if (nextRole === 'MEMBER') {
    const adminCount = await c.env.DB.prepare(
      "SELECT COUNT(*) AS cnt FROM chit_members WHERE chit_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
    )
      .bind(chitId)
      .first<{ cnt: number }>();
    if ((adminCount?.cnt ?? 0) <= 1 && targetUserId === user.id) {
      return c.json({ error: 'Cannot demote the last remaining admin' }, 400);
    }
  }

  await c.env.DB.prepare(
    'UPDATE chit_members SET role = ? WHERE chit_id = ? AND user_id = ?',
  )
    .bind(nextRole, chitId, targetUserId)
    .run();

  return c.json({ ok: true, role: nextRole });
});

chitRoutes.post('/:id/members/:targetUserId/dropout', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');
  const targetUserId = c.req.param('targetUserId');

  const caller = await c.env.DB.prepare(
    "SELECT role FROM chit_members WHERE chit_id = ? AND user_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first<{ role: string }>();

  if (!caller || (caller.role !== 'ADMIN' && user.id !== targetUserId)) {
    return c.json({ error: 'Forbidden' }, 403);
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'Chit not found' }, 404);

  const paidSumRow = await c.env.DB.prepare(
    "SELECT COALESCE(SUM(base_amount), 0) AS total FROM contributions WHERE chit_id = ? AND user_id = ? AND status = 'PAID'",
  )
    .bind(chitId, targetUserId)
    .first<{ total: number }>();

  const principalPaid = paidSumRow?.total ?? 0;
  const { refundAmount, forfeitedToPartyFund } = calculateDropoutRefund(chit, principalPaid);

  await c.env.DB.prepare(
    `UPDATE chit_members
     SET status = 'DROPPED', dropped_at = datetime('now'), refund_amount = ?, forfeited_amount = ?
     WHERE chit_id = ? AND user_id = ?`,
  )
    .bind(refundAmount, forfeitedToPartyFund, chitId, targetUserId)
    .run();

  if (refundAmount > 0) {
    await c.env.DB.prepare(
      `INSERT INTO ledger_entries (id, chit_id, entry_type, amount, direction, bucket, reference_id, note, created_by)
       VALUES (?, ?, 'DROPOUT_REFUND', ?, 'OUT', 'POT', ?, ?, ?)`,
    )
      .bind(
        crypto.randomUUID(),
        chitId,
        refundAmount,
        targetUserId,
        `Drop-out refund (${chit.dropout_refund_policy})`,
        user.id,
      )
      .run();
  }

  if (forfeitedToPartyFund > 0) {
    await c.env.DB.prepare(
      `INSERT INTO ledger_entries (id, chit_id, entry_type, amount, direction, bucket, reference_id, note, created_by)
       VALUES (?, ?, 'DROPOUT_FORFEIT', ?, 'IN', 'PARTY_FUND', ?, ?, ?)`,
    )
      .bind(
        crypto.randomUUID(),
        chitId,
        forfeitedToPartyFund,
        targetUserId,
        'Drop-out deduction added to Party Fund',
        user.id,
      )
      .run();
  }

  return c.json({ ok: true, principalPaid, refundAmount, forfeitedToPartyFund });
});
