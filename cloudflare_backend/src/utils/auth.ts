import { Context, Next } from 'hono';
import { AppBindings, AppVariables, AuthUser } from '../types';
import { verifyJwt } from './crypto';

export function getJwtSecret(env: AppBindings): string {
  if (!env.JWT_SECRET) {
    throw new Error('JWT_SECRET is not configured. Set it with `wrangler secret put JWT_SECRET`.');
  }
  return env.JWT_SECRET;
}

export async function requireAuth(
  c: Context<{ Bindings: AppBindings; Variables: AppVariables }>,
  next: Next,
) {
  const authHeader = c.req.header('Authorization') ?? '';
  if (!authHeader.startsWith('Bearer ')) {
    return c.json({ error: 'Unauthorized: missing bearer token' }, 401);
  }
  const token = authHeader.slice(7).trim();
  if (!token) {
    return c.json({ error: 'Unauthorized: empty token' }, 401);
  }
  let secret: string;
  try {
    secret = getJwtSecret(c.env);
  } catch {
    return c.json({ error: 'Server authentication is not configured' }, 500);
  }

  const payload = await verifyJwt(token, secret);
  if (!payload) {
    return c.json({ error: 'Unauthorized: invalid or expired token' }, 401);
  }

  const user = await c.env.DB.prepare(
    'SELECT id, email, name, phone, upi_id, avatar_color FROM users WHERE id = ?',
  )
    .bind(payload.sub)
    .first<AuthUser>();

  if (!user) {
    return c.json({ error: 'Unauthorized: user not found' }, 401);
  }

  c.set('user', user);
  await next();
}
