import { Hono } from 'hono';
import { AppBindings, AppVariables, ChitRow } from '../types';
import { requireAuth } from '../utils/auth';
import { computeChitPotLedger } from '../utils/ledger';

export const withdrawalRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

withdrawalRoutes.use('*', requireAuth);

withdrawalRoutes.get('/:id/withdrawals', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const member = await c.env.DB.prepare(
    'SELECT role FROM chit_members WHERE chit_id = ? AND user_id = ?',
  )
    .bind(chitId, user.id)
    .first();
  if (!member) return c.json({ error: 'Forbidden' }, 403);

  const withdrawals = await c.env.DB.prepare(
    `SELECT w.*, u.name AS requester_name
     FROM withdrawals w
     JOIN users u ON u.id = w.requested_by
     WHERE w.chit_id = ?
     ORDER BY w.created_at DESC`,
  )
    .bind(chitId)
    .all<{ id: string }>();

  const approvals = await c.env.DB.prepare(
    `SELECT wa.*, u.name AS admin_name
     FROM withdrawal_approvals wa
     JOIN users u ON u.id = wa.admin_user_id
     JOIN withdrawals w ON w.id = wa.withdrawal_id
     WHERE w.chit_id = ?`,
  )
    .bind(chitId)
    .all<{ withdrawal_id: string; admin_user_id: string; decision: string; admin_name: string }>();

  const enriched = withdrawals.results.map((w) => {
    const votes = approvals.results.filter((a) => a.withdrawal_id === w.id);
    const approveCount = votes.filter((v) => v.decision === 'APPROVE').length;
    const rejectCount = votes.filter((v) => v.decision === 'REJECT').length;
    return { ...w, votes, approveCount, rejectCount };
  });

  return c.json({ withdrawals: enriched });
});

withdrawalRoutes.post('/:id/withdrawals', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const member = await c.env.DB.prepare(
    "SELECT role FROM chit_members WHERE chit_id = ? AND user_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first<{ role: string }>();
  if (!member) return c.json({ error: 'Forbidden' }, 403);

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);

  const body = await c.req.json<{
    title?: string;
    category?: string;
    vendorUpi?: string;
    amount?: number;
    usePartyFund?: boolean;
  }>();

  const title = (body.title ?? '').trim();
  const amount = Number(body.amount ?? 0);
  const usePartyFund = Boolean(body.usePartyFund);

  if (!title || amount <= 0) {
    return c.json({ error: 'Title and positive amount are required' }, 400);
  }

  const activeCountRow = await c.env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM chit_members WHERE chit_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId)
    .first<{ cnt: number }>();
  const adminCountRow = await c.env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM chit_members WHERE chit_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId)
    .first<{ cnt: number }>();

  const ledger = await computeChitPotLedger(c.env.DB, chit, activeCountRow?.cnt ?? 1);
  if (usePartyFund && amount > ledger.partyFund) {
    return c.json({ error: `Insufficient Party Fund (available ₹${ledger.partyFund})` }, 400);
  }
  if (!usePartyFund && amount > ledger.available) {
    return c.json({ error: `Insufficient Pot balance (available ₹${ledger.available})` }, 400);
  }

  const adminCount = Math.max(1, adminCountRow?.cnt ?? 1);
  const requiredApprovals = Math.min(chit.required_approvals, adminCount);
  const withdrawalId = `wdr_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;

  await c.env.DB.prepare(
    `INSERT INTO withdrawals (
      id, chit_id, requested_by, title, category, vendor_upi, amount, use_party_fund, status, required_approvals
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'PENDING', ?)`,
  )
    .bind(
      withdrawalId,
      chitId,
      user.id,
      title,
      (body.category ?? 'Stay').trim(),
      (body.vendorUpi ?? '').trim(),
      Math.round(amount),
      usePartyFund ? 1 : 0,
      requiredApprovals,
    )
    .run();

  let status = 'PENDING';
  if (member.role === 'ADMIN') {
    await c.env.DB.prepare(
      `INSERT INTO withdrawal_approvals (id, withdrawal_id, admin_user_id, decision, comment)
       VALUES (?, ?, ?, 'APPROVE', 'Requester auto-approval')`,
    )
      .bind(crypto.randomUUID(), withdrawalId, user.id)
      .run();

    if (requiredApprovals <= 1) {
      status = 'APPROVED';
      await finalizeApprovedWithdrawal(c.env.DB, {
        id: withdrawalId,
        chitId,
        amount: Math.round(amount),
        usePartyFund,
        title,
        actorId: user.id,
      });
    }
  }

  return c.json({ id: withdrawalId, status, requiredApprovals }, 201);
});

withdrawalRoutes.post('/:id/withdrawals/:wid/vote', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');
  const wid = c.req.param('wid');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) {
    return c.json({ error: 'Only active admins can approve or reject withdrawals' }, 403);
  }

  const withdrawal = await c.env.DB.prepare(
    'SELECT * FROM withdrawals WHERE id = ? AND chit_id = ?',
  )
    .bind(wid, chitId)
    .first<{
      id: string;
      title: string;
      amount: number;
      use_party_fund: number;
      status: string;
      required_approvals: number;
    }>();

  if (!withdrawal) return c.json({ error: 'Withdrawal not found' }, 404);
  if (withdrawal.status !== 'PENDING') {
    return c.json({ error: `Withdrawal is already ${withdrawal.status}` }, 409);
  }

  const body = await c.req.json<{ decision?: 'APPROVE' | 'REJECT'; comment?: string }>();
  const decision = body.decision === 'REJECT' ? 'REJECT' : 'APPROVE';

  await c.env.DB.prepare(
    `INSERT INTO withdrawal_approvals (id, withdrawal_id, admin_user_id, decision, comment, decided_at)
     VALUES (?, ?, ?, ?, ?, datetime('now'))
     ON CONFLICT(withdrawal_id, admin_user_id) DO UPDATE SET
       decision = excluded.decision, comment = excluded.comment, decided_at = datetime('now')`,
  )
    .bind(crypto.randomUUID(), wid, user.id, decision, (body.comment ?? '').trim())
    .run();

  const votes = await c.env.DB.prepare(
    'SELECT decision FROM withdrawal_approvals WHERE withdrawal_id = ?',
  )
    .bind(wid)
    .all<{ decision: string }>();

  const approveCount = votes.results.filter((v) => v.decision === 'APPROVE').length;
  const rejectCount = votes.results.filter((v) => v.decision === 'REJECT').length;

  const adminCountRow = await c.env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM chit_members WHERE chit_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId)
    .first<{ cnt: number }>();
  const adminCount = Math.max(1, adminCountRow?.cnt ?? 1);

  let nextStatus = 'PENDING';
  if (approveCount >= withdrawal.required_approvals) {
    nextStatus = 'APPROVED';
    await finalizeApprovedWithdrawal(c.env.DB, {
      id: wid,
      chitId,
      amount: withdrawal.amount,
      usePartyFund: withdrawal.use_party_fund === 1,
      title: withdrawal.title,
      actorId: user.id,
    });
  } else if (rejectCount > adminCount - withdrawal.required_approvals) {
    nextStatus = 'REJECTED';
    await c.env.DB.prepare(
      "UPDATE withdrawals SET status = 'REJECTED', resolved_at = datetime('now') WHERE id = ?",
    )
      .bind(wid)
      .run();
  }

  return c.json({ ok: true, status: nextStatus, approveCount, rejectCount });
});

async function finalizeApprovedWithdrawal(
  db: D1Database,
  params: {
    id: string;
    chitId: string;
    amount: number;
    usePartyFund: boolean;
    title: string;
    actorId: string;
  },
) {
  await db
    .prepare("UPDATE withdrawals SET status = 'APPROVED', resolved_at = datetime('now') WHERE id = ?")
    .bind(params.id)
    .run();

  await db
    .prepare(
      `INSERT INTO ledger_entries (id, chit_id, entry_type, amount, direction, bucket, reference_id, note, created_by)
       VALUES (?, ?, ?, ?, 'OUT', ?, ?, ?, ?)`,
    )
    .bind(
      crypto.randomUUID(),
      params.chitId,
      params.usePartyFund ? 'PARTY_SPEND' : 'WITHDRAWAL',
      params.amount,
      params.usePartyFund ? 'PARTY_FUND' : 'POT',
      params.id,
      params.title,
      params.actorId,
    )
    .run();
}
