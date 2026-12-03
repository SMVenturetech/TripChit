import { Hono } from 'hono';
import { AppBindings, AppVariables, ChitRow } from '../types';
import { requireAuth } from '../utils/auth';
import { buildReminderEmailHtml, sendEmailViaResend } from '../utils/email';
import { sendFcmPush } from '../utils/fcm';
import { calculateLateFee, getCurrentChitMonthIndex } from '../utils/ledger';

export const reminderRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

export async function dispatchUnpaidRemindersForChit(
  env: AppBindings,
  chit: ChitRow,
): Promise<{ remindedCount: number; fcmSent: number; emailsSent: number }> {
  const currentMonth = getCurrentChitMonthIndex(chit.start_year_month, chit.total_months);
  const { lateFee } = calculateLateFee(chit, currentMonth);

  const unpaidMembers = await env.DB.prepare(
    `SELECT u.id, u.name, u.email, u.phone
     FROM chit_members cm
     JOIN users u ON u.id = cm.user_id
     WHERE cm.chit_id = ? AND cm.status = 'ACTIVE'
       AND NOT EXISTS (
         SELECT 1 FROM contributions c
         WHERE c.chit_id = cm.chit_id
           AND c.user_id = cm.user_id
           AND c.month_index = ?
           AND c.status IN ('PAID', 'PENDING_VERIFY')
       )`,
  )
    .bind(chit.id, currentMonth)
    .all<{ id: string; name: string; email: string; phone: string }>();

  let emailsSent = 0;
  const fcmTokens: string[] = [];

  for (const m of unpaidMembers.results) {
    const emailRes = await sendEmailViaResend(env, {
      to: m.email,
      subject: `Reminder: Month ${currentMonth} installment due for ${chit.name}`,
      html: buildReminderEmailHtml({
        memberName: m.name,
        chitName: chit.name,
        monthLabel: `Month ${currentMonth}`,
        amount: chit.monthly_amount,
        lateFee,
        upiId: chit.upi_id,
      }),
    });

    if (emailRes.sent) emailsSent++;

    await env.DB.prepare(
      `INSERT INTO reminder_logs (id, chit_id, user_id, month_index, channel, status, detail)
       VALUES (?, ?, ?, ?, 'EMAIL', ?, ?)`,
    )
      .bind(
        crypto.randomUUID(),
        chit.id,
        m.id,
        currentMonth,
        emailRes.sent ? 'SENT' : 'SKIPPED',
        emailRes.error ?? 'ok',
      )
      .run();

    const tokens = await env.DB.prepare('SELECT token FROM device_tokens WHERE user_id = ?')
      .bind(m.id)
      .all<{ token: string }>();
    for (const t of tokens.results) {
      fcmTokens.push(t.token);
    }
  }

  const fcmRes = await sendFcmPush(env, {
    tokens: fcmTokens,
    title: `${chit.name} • Month ${currentMonth} Due`,
    body:
      lateFee > 0
        ? `₹${chit.monthly_amount} + ₹${lateFee} late fee due. Tap to pay via UPI.`
        : `₹${chit.monthly_amount} installment is open. Tap to pay via UPI.`,
    data: { chitId: chit.id, monthIndex: String(currentMonth), type: 'WEEKLY_REMINDER' },
  });

  return {
    remindedCount: unpaidMembers.results.length,
    fcmSent: fcmRes.sentCount,
    emailsSent,
  };
}

export async function runWeeklyUnpaidReminders(env: AppBindings): Promise<{
  chitsScanned: number;
  totalUnpaidReminded: number;
}> {
  const activeChits = await env.DB.prepare("SELECT * FROM chits WHERE status = 'ACTIVE'").all<ChitRow>();
  let totalUnpaidReminded = 0;

  for (const chit of activeChits.results) {
    const res = await dispatchUnpaidRemindersForChit(env, chit);
    totalUnpaidReminded += res.remindedCount;
  }

  console.log(
    JSON.stringify({
      message: 'Weekly unpaid reminder cron completed',
      chitsScanned: activeChits.results.length,
      totalUnpaidReminded,
    }),
  );

  return { chitsScanned: activeChits.results.length, totalUnpaidReminded };
}

reminderRoutes.post('/:id/remind', requireAuth, async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const admin = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND role = 'ADMIN' AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!admin) return c.json({ error: 'Only admins can trigger squad reminders' }, 403);

  const chit = await c.env.DB.prepare('SELECT * FROM chits WHERE id = ?')
    .bind(chitId)
    .first<ChitRow>();
  if (!chit) return c.json({ error: 'TripChit not found' }, 404);

  const summary = await dispatchUnpaidRemindersForChit(c.env, chit);
  return c.json({ ok: true, ...summary });
});
