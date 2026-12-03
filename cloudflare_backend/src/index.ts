import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { AppBindings, AppVariables } from './types';
import { authRoutes } from './routes/auth';
import { chitRoutes } from './routes/chits';
import { contributionRoutes } from './routes/contributions';
import { withdrawalRoutes } from './routes/withdrawals';
import { dealsRoutes } from './routes/deals';
import { reminderRoutes, runWeeklyUnpaidReminders } from './routes/reminders';

const app = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

app.use(
  '*',
  cors({
    origin: '*',
    allowMethods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
    allowHeaders: ['Content-Type', 'Authorization'],
  }),
);

app.use('*', async (c, next) => {
  const start = Date.now();
  await next();
  console.log(
    JSON.stringify({
      message: 'http_request',
      method: c.req.method,
      path: c.req.path,
      status: c.res.status,
      durationMs: Date.now() - start,
    }),
  );
});

app.get('/health', (c) => {
  return c.json({
    ok: true,
    service: 'tripchit-api',
    timestamp: new Date().toISOString(),
  });
});

app.route('/api/auth', authRoutes);
app.route('/api/deals', dealsRoutes);
app.route('/api/chits', chitRoutes);
app.route('/api/chits', contributionRoutes);
app.route('/api/chits', withdrawalRoutes);
app.route('/api/chits', reminderRoutes);

app.onError((err, c) => {
  console.error(
    JSON.stringify({
      message: 'unhandled_error',
      path: c.req.path,
      error: err instanceof Error ? err.message : String(err),
    }),
  );
  return c.json({ error: 'Internal server error' }, 500);
});

export default {
  fetch: app.fetch,
  async scheduled(_controller: ScheduledController, env: AppBindings, ctx: ExecutionContext) {
    ctx.waitUntil(runWeeklyUnpaidReminders(env));
  },
} satisfies ExportedHandler<AppBindings>;
