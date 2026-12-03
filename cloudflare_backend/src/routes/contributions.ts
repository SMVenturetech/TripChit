import { Hono } from 'hono';
import { AppBindings, AppVariables, ChitRow } from '../types';
import { requireAuth } from '../utils/auth';
import { sendFcmPush } from '../utils/fcm';
import { calculateLateFee, computeChitPotLedger } from '../utils/ledger';

export const contributionRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

contributionRoutes.use('*', requireAuth);

contributionRoutes.post('/:id/contributions', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const member = await c.env.DB.prepare(
    "SELECT status, joined_month_index FROM chit_members WHERE chit_id = ? AND user_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first<{ status: string; joined_month_index: number }>();

  if (!member) {
    return c.json({ error: 'Only active members can submit installments' }, 403);
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);
  if (chit.plan_locked !== 1) {
    return c.json({ error: 'Lock the chit plan before submitting installment payments' }, 409);
  }

  const body = await c.req.json<{
    monthIndex?: number;
    monthIndices?: number[];
    isUpfront?: boolean;
    utrNumber?: string;
    screenshotData?: string;
    note?: string;
  }>();

  const rawMonths =
    body.monthIndices && body.monthIndices.length > 0
      ? body.monthIndices
      : [Number(body.monthIndex ?? 1)];
  const monthIndices = Array.from(new Set(rawMonths.map(Number))).filter(
    (m) => Number.isInteger(m) && m >= 1 && m <= chit.total_months,
  );

  const utrNumber = (body.utrNumber ?? '').trim();
  const screenshotData = (body.screenshotData ?? '').trim();

  if (monthIndices.length === 0) {
    return c.json({ error: `Select valid month(s) between 1 and ${chit.total_months}` }, 400);
  }
  if (!utrNumber || utrNumber.length < 6) {
    return c.json({ error: 'Valid UTR / Transaction reference (min 6 chars) is required' }, 400);
  }
  if (screenshotData.length > 750_000) {
    return c.json({ error: 'Screenshot payload too large (max ~500KB)' }, 400);
  }

  const createdIds: string[] = [];
  let grandTotal = 0;
  let totalLate = 0;

  for (const monthIndex of monthIndices) {
    const existingPaid = await c.env.DB.prepare(
      "SELECT id FROM contributions WHERE chit_id = ? AND user_id = ? AND month_index = ? AND status IN ('PAID', 'PENDING_VERIFY')",
    )
      .bind(chitId, user.id, monthIndex)
      .first();

    if (existingPaid) {
      return c.json(
        { error: `Installment for month ${monthIndex} is already paid or pending verification` },
        409,
      );
    }

    const isUpfrontCatchup = Boolean(body.isUpfront) || monthIndex < (member.joined_month_index ?? 1);
    const { lateFee } = isUpfrontCatchup ? { lateFee: 0 } : calculateLateFee(chit, monthIndex);
    const baseAmount = chit.monthly_amount;
    const totalAmount = baseAmount + lateFee;
    const contribId = `pay_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;

    await c.env.DB.prepare(
      `INSERT INTO contributions (
        id, chit_id, user_id, month_index, base_amount, late_fee_amount, total_amount,
        utr_number, screenshot_data, note, is_upfront, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'PENDING_VERIFY')`,
    )
      .bind(
        contribId,
        chitId,
        user.id,
        monthIndex,
        baseAmount,
        lateFee,
        totalAmount,
        utrNumber,
        createdIds.length === 0 ? screenshotData : '',
        (body.note ?? (isUpfrontCatchup ? 'Upfront catch-up' : '')).trim(),
        isUpfrontCatchup ? 1 : 0,
      )
      .run();

    createdIds.push(contribId);
    grandTotal += totalAmount;
    totalLate += lateFee;
  }

  // Notify admins via FCM hook
  const adminTokens = await c.env.DB.prepare(
    `SELECT dt.token FROM device_tokens dt
     JOIN chit_members cm ON cm.user_id = dt.user_id
     WHERE cm.chit_id = ? AND cm.role = 'ADMIN' AND cm.status = 'ACTIVE'`,
  )
    .bind(chitId)
    .all<{ token: string }>();

  c.executionCtx.waitUntil(
    sendFcmPush(c.env, {
      tokens: adminTokens.results.map((r) => r.token),
      title: `Verify payment: ${user.name}`,
      body: `${monthIndices.length} month(s) • ₹${grandTotal} (UTR ${utrNumber}) in ${chit.name}`,
      data: { chitId, contribId: createdIds[0], type: 'PAYMENT_SUBMITTED' },
    }),
  );

  return c.json(
    {
      id: createdIds[0],
      ids: createdIds,
      monthsCount: monthIndices.length,
      lateFee: totalLate,
      totalAmount: grandTotal,
      status: 'PENDING_VERIFY',
    },
    201,
  );
});

contributionRoutes.get('/:id/contributions/pending', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const isMember = await c.env.DB.prepare(
    'SELECT role FROM chit_members WHERE chit_id = ? AND user_id = ?',
  )
    .bind(chitId, user.id)
    .first<{ role: string }>();
  if (!isMember) return c.json({ error: 'Forbidden' }, 403);

  const rows = await c.env.DB.prepare(
    `SELECT c.*, u.name AS member_name, u.email AS member_email, u.phone AS member_phone
     FROM contributions c
     JOIN users u ON u.id = c.user_id
     WHERE c.chit_id = ? AND c.status = 'PENDING_VERIFY'
     ORDER BY c.submitted_at ASC`,
  )
    .bind(chitId)
    .all();

  return c.json({ pending: rows.results });
});

contributionRoutes.post('/:id/contributions/:contribId/verify', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');
  const contribId = c.req.param('contribId');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) {
    return c.json({ error: 'Only active admins can verify payments' }, 403);
  }

  const contrib = await c.env.DB.prepare(
    'SELECT * FROM contributions WHERE id = ? AND chit_id = ?',
  )
    .bind(contribId, chitId)
    .first<{
      id: string;
      user_id: string;
      month_index: number;
      base_amount: number;
      late_fee_amount: number;
      total_amount: number;
      utr_number: string;
      status: string;
    }>();

  if (!contrib) return c.json({ error: 'Contribution not found' }, 404);
  if (contrib.status !== 'PENDING_VERIFY') {
    return c.json({ error: 'Contribution has already been processed' }, 409);
  }

  const body = await c.req.json<{ decision?: 'APPROVE' | 'REJECT'; reason?: string }>();
  const decision = body.decision === 'REJECT' ? 'REJECT' : 'APPROVE';

  if (decision === 'REJECT') {
    await c.env.DB.prepare(
      `UPDATE contributions
       SET status = 'REJECTED', rejection_reason = ?, verified_by = ?, verified_at = datetime('now')
       WHERE id = ?`,
    )
      .bind((body.reason ?? 'UTR mismatch').trim(), user.id, contribId)
      .run();

    return c.json({ ok: true, status: 'REJECTED' });
  }

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);

  const countRow = await c.env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM chit_members WHERE chit_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId)
    .first<{ cnt: number }>();
  const prevLedger = await computeChitPotLedger(c.env.DB, chit, countRow?.cnt ?? 1);

  await c.env.DB.prepare(
    `UPDATE contributions
     SET status = 'PAID', verified_by = ?, verified_at = datetime('now')
     WHERE id = ?`,
  )
    .bind(user.id, contribId)
    .run();

  await c.env.DB.prepare(
    `INSERT INTO ledger_entries (id, chit_id, entry_type, amount, direction, bucket, reference_id, note, created_by)
     VALUES (?, ?, 'CONTRIBUTION', ?, 'IN', 'POT', ?, ?, ?)`,
  )
    .bind(
      crypto.randomUUID(),
      chitId,
      contrib.base_amount,
      contribId,
      `Month ${contrib.month_index} installment (UTR ${contrib.utr_number})`,
      contrib.user_id,
    )
    .run();

  if (contrib.late_fee_amount > 0) {
    await c.env.DB.prepare(
      `INSERT INTO ledger_entries (id, chit_id, entry_type, amount, direction, bucket, reference_id, note, created_by)
       VALUES (?, ?, 'LATE_FEE', ?, 'IN', 'PARTY_FUND', ?, ?, ?)`,
    )
      .bind(
        crypto.randomUUID(),
        chitId,
        contrib.late_fee_amount,
        contribId,
        `Month ${contrib.month_index} late fee → Party Fund`,
        contrib.user_id,
      )
      .run();
  }

  const nextLedger = await computeChitPotLedger(c.env.DB, chit, countRow?.cnt ?? 1);
  const newlyUnlocked = nextLedger.milestones.filter(
    (m, i) => m.unlocked && !prevLedger.milestones[i]?.unlocked,
  );

  // Notify payer (and squad if milestone unlocked)
  const memberTokens = await c.env.DB.prepare(
    'SELECT token FROM device_tokens WHERE user_id = ?',
  )
    .bind(contrib.user_id)
    .all<{ token: string }>();

  c.executionCtx.waitUntil(
    sendFcmPush(c.env, {
      tokens: memberTokens.results.map((r) => r.token),
      title: `Payment verified • ${chit.name}`,
      body: `Month ${contrib.month_index} (₹${contrib.total_amount}) is marked PAID.`,
      data: { chitId, contribId, type: 'PAYMENT_VERIFIED' },
    }),
  );

  if (newlyUnlocked.length > 0) {
    const squadTokens = await c.env.DB.prepare(
      `SELECT dt.token FROM device_tokens dt
       JOIN chit_members cm ON cm.user_id = dt.user_id
       WHERE cm.chit_id = ? AND cm.status = 'ACTIVE'`,
    )
      .bind(chitId)
      .all<{ token: string }>();
    const top = newlyUnlocked[newlyUnlocked.length - 1];
    c.executionCtx.waitUntil(
      sendFcmPush(c.env, {
        tokens: squadTokens.results.map((r) => r.token),
        title: `Milestone ${top.percent}% Unlocked!`,
        body: `${chit.name} reached ${top.percent}% (${top.title})`,
        data: { chitId, type: 'MILESTONE_UNLOCKED', percent: String(top.percent) },
      }),
    );
  }

  return c.json({ ok: true, status: 'PAID', ledger: nextLedger, newlyUnlocked });
});
