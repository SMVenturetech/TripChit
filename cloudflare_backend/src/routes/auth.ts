import { Hono } from 'hono';
import { AppBindings, AppVariables, AuthUser } from '../types';
import { generateNumericOtp, sha256Hex, signJwt, timingSafeEqualStrings } from '../utils/crypto';
import { getJwtSecret, requireAuth } from '../utils/auth';
import { buildOtpEmailHtml, sendEmailViaResend } from '../utils/email';

export const authRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

const AVATAR_PALETTE = ['#10B981', '#0EA5E9', '#8B5CF6', '#F59E0B', '#EC4899', '#14B8A6'];

authRoutes.post('/request-otp', async (c) => {
  type ReqOtpBody = { email?: string; name?: string };
  const body = await c.req.json<ReqOtpBody>().catch((): ReqOtpBody => ({}));
  const email = (body.email ?? '').trim().toLowerCase();
  if (!email || !email.includes('@')) {
    return c.json({ error: 'Valid email address is required' }, 400);
  }

  const otp = generateNumericOtp(6);
  const codeHash = await sha256Hex(`${email}:${otp}`);
  const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();

  await c.env.DB.prepare(
    'INSERT INTO otp_codes (id, email, code_hash, expires_at, used) VALUES (?, ?, ?, ?, 0)',
  )
    .bind(crypto.randomUUID(), email, codeHash, expiresAt)
    .run();

  const emailResult = await sendEmailViaResend(c.env, {
    to: email,
    subject: `${otp} is your TripChit verification code`,
    html: buildOtpEmailHtml(otp, c.env.APP_NAME || 'TripChit'),
  });

  const allowEcho = c.env.ALLOW_DEV_OTP_ECHO === 'true';
  if (!emailResult.sent && !allowEcho) {
    return c.json(
      { error: `Failed to send verification email: ${emailResult.error ?? 'Resend error'}` },
      502,
    );
  }

  return c.json({
    ok: true,
    emailSent: emailResult.sent,
    expiresInSeconds: 600,
    ...(allowEcho ? { devOtp: otp } : {}),
  });
});

authRoutes.post('/verify-otp', async (c) => {
  type VerifyOtpBody = { email?: string; otp?: string; name?: string; phone?: string };
  const body = await c.req.json<VerifyOtpBody>().catch((): VerifyOtpBody => ({}));
  const email = (body.email ?? '').trim().toLowerCase();
  const otp = (body.otp ?? '').trim();

  if (!email || otp.length !== 6) {
    return c.json({ error: 'Email and 6-digit OTP are required' }, 400);
  }

  const latest = await c.env.DB.prepare(
    `SELECT id, code_hash, expires_at FROM otp_codes
     WHERE email = ? AND used = 0
     ORDER BY created_at DESC LIMIT 1`,
  )
    .bind(email)
    .first<{ id: string; code_hash: string; expires_at: string }>();

  if (!latest) {
    return c.json({ error: 'No active OTP found. Please request a new code.' }, 401);
  }
  if (new Date(latest.expires_at).getTime() < Date.now()) {
    return c.json({ error: 'OTP has expired. Please request a new code.' }, 401);
  }

  const candidateHash = await sha256Hex(`${email}:${otp}`);
  if (!timingSafeEqualStrings(candidateHash, latest.code_hash)) {
    return c.json({ error: 'Invalid OTP code' }, 401);
  }

  await c.env.DB.prepare('UPDATE otp_codes SET used = 1 WHERE id = ?').bind(latest.id).run();

  let user = await c.env.DB.prepare(
    'SELECT id, email, name, phone, upi_id, avatar_color FROM users WHERE email = ?',
  )
    .bind(email)
    .first<AuthUser>();

  if (!user) {
    const userId = `usr_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
    const defaultName = (body.name ?? '').trim() || email.split('@')[0];
    const color = AVATAR_PALETTE[Math.floor(Math.random() * AVATAR_PALETTE.length)];
    await c.env.DB.prepare(
      'INSERT INTO users (id, email, name, phone, avatar_color) VALUES (?, ?, ?, ?, ?)',
    )
      .bind(userId, email, defaultName, (body.phone ?? '').trim(), color)
      .run();
    user = {
      id: userId,
      email,
      name: defaultName,
      phone: (body.phone ?? '').trim(),
      upi_id: '',
      avatar_color: color,
    };
  }

  const secret = getJwtSecret(c.env);
  const token = await signJwt({ sub: user.id, email: user.email }, secret);

  return c.json({ token, user });
});

authRoutes.get('/me', requireAuth, async (c) => {
  return c.json({ user: c.get('user') });
});

authRoutes.patch('/me', requireAuth, async (c) => {
  const user = c.get('user');
  type UpdateMeBody = { name?: string; phone?: string; upiId?: string };
  const body = await c.req.json<UpdateMeBody>().catch((): UpdateMeBody => ({}));
  const name = body.name?.trim() || user.name;
  const phone = body.phone !== undefined ? body.phone.trim() : user.phone;
  const upiId = body.upiId !== undefined ? body.upiId.trim() : user.upi_id;

  await c.env.DB.prepare('UPDATE users SET name = ?, phone = ?, upi_id = ? WHERE id = ?')
    .bind(name, phone, upiId, user.id)
    .run();

  return c.json({ user: { ...user, name, phone, upi_id: upiId } });
});

authRoutes.post('/device-token', requireAuth, async (c) => {
  const user = c.get('user');
  type DeviceTokenBody = { token?: string; platform?: string };
  const body = await c.req.json<DeviceTokenBody>().catch((): DeviceTokenBody => ({}));
  const token = (body.token ?? '').trim();
  const platform = (body.platform ?? 'android').trim();
  if (!token) {
    return c.json({ error: 'Device token is required' }, 400);
  }
  await c.env.DB.prepare(
    `INSERT INTO device_tokens (id, user_id, token, platform, updated_at)
     VALUES (?, ?, ?, ?, datetime('now'))
     ON CONFLICT(user_id, token) DO UPDATE SET platform = excluded.platform, updated_at = datetime('now')`,
  )
    .bind(crypto.randomUUID(), user.id, token, platform)
    .run();

  return c.json({ ok: true });
});
