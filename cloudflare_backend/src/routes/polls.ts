import { Hono } from 'hono';
import { AppBindings, AppVariables } from '../types';
import { requireAuth } from '../utils/auth';

export const pollRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

pollRoutes.use('*', requireAuth);

pollRoutes.get('/:id/polls', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const member = await c.env.DB.prepare(
    'SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ?',
  )
    .bind(chitId, user.id)
    .first();
  if (!member) return c.json({ error: 'Forbidden' }, 403);

  const pollsRes = await c.env.DB.prepare(
    `SELECT p.*, u.name AS creator_name
     FROM polls p
     JOIN users u ON u.id = p.created_by
     WHERE p.chit_id = ?
     ORDER BY p.is_closed ASC, p.created_at DESC`,
  )
    .bind(chitId)
    .all<{
      id: string;
      chit_id: string;
      created_by: string;
      creator_name: string;
      question: string;
      category: string;
      allow_multiple: number;
      closes_at: string | null;
      is_closed: number;
      created_at: string;
    }>();

  const optionsRes = await c.env.DB.prepare(
    `SELECT po.* FROM poll_options po
     JOIN polls p ON p.id = po.poll_id
     WHERE p.chit_id = ?`,
  )
    .bind(chitId)
    .all<{ id: string; poll_id: string; label: string; deal_url: string }>();

  const votesRes = await c.env.DB.prepare(
    `SELECT pv.poll_id, pv.option_id, pv.user_id, u.name AS voter_name
     FROM poll_votes pv
     JOIN polls p ON p.id = pv.poll_id
     JOIN users u ON u.id = pv.user_id
     WHERE p.chit_id = ?`,
  )
    .bind(chitId)
    .all<{ poll_id: string; option_id: string; user_id: string; voter_name: string }>();

  const enriched = pollsRes.results.map((poll) => {
    const pollVotes = votesRes.results.filter((v) => v.poll_id === poll.id);
    const uniqueVoters = new Set(pollVotes.map((v) => v.user_id)).size;
    const options = optionsRes.results
      .filter((o) => o.poll_id === poll.id)
      .map((opt) => {
        const optVotes = pollVotes.filter((v) => v.option_id === opt.id);
        return {
          ...opt,
          voteCount: optVotes.length,
          votedByMe: optVotes.some((v) => v.user_id === user.id),
          voters: optVotes.map((v) => v.voter_name),
        };
      });
    return {
      ...poll,
      allowMultiple: poll.allow_multiple === 1,
      isClosed: poll.is_closed === 1,
      totalVoters: uniqueVoters,
      options,
    };
  });

  return c.json({ polls: enriched });
});

pollRoutes.post('/:id/polls', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');

  const member = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!member) return c.json({ error: 'Forbidden' }, 403);

  const body = await c.req.json<{
    question?: string;
    category?: string;
    allowMultiple?: boolean;
    closesAt?: string;
    options?: Array<{ label: string; dealUrl?: string } | string>;
  }>();

  const question = (body.question ?? '').trim();
  const rawOptions = body.options ?? [];
  const options = rawOptions
    .map((o) =>
      typeof o === 'string'
        ? { label: o.trim(), dealUrl: '' }
        : { label: (o.label ?? '').trim(), dealUrl: (o.dealUrl ?? '').trim() },
    )
    .filter((o) => o.label.length > 0);

  if (!question || options.length < 2) {
    return c.json({ error: 'Question and at least 2 options are required' }, 400);
  }

  const pollId = `pol_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
  await c.env.DB.prepare(
    `INSERT INTO polls (id, chit_id, created_by, question, category, allow_multiple, closes_at)
     VALUES (?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      pollId,
      chitId,
      user.id,
      question,
      (body.category ?? 'Destination').trim(),
      body.allowMultiple ? 1 : 0,
      body.closesAt ?? null,
    )
    .run();

  for (const opt of options) {
    await c.env.DB.prepare(
      'INSERT INTO poll_options (id, poll_id, label, deal_url) VALUES (?, ?, ?, ?)',
    )
      .bind(crypto.randomUUID(), pollId, opt.label, opt.dealUrl)
      .run();
  }

  return c.json({ id: pollId }, 201);
});

pollRoutes.post('/:id/polls/:pollId/vote', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');
  const pollId = c.req.param('pollId');

  const member = await c.env.DB.prepare(
    "SELECT id FROM chit_members WHERE chit_id = ? AND user_id = ? AND status = 'ACTIVE'",
  )
    .bind(chitId, user.id)
    .first();
  if (!member) return c.json({ error: 'Forbidden' }, 403);

  const poll = await c.env.DB.prepare(
    'SELECT id, allow_multiple, is_closed FROM polls WHERE id = ? AND chit_id = ?',
  )
    .bind(pollId, chitId)
    .first<{ id: string; allow_multiple: number; is_closed: number }>();

  if (!poll) return c.json({ error: 'Poll not found' }, 404);
  if (poll.is_closed === 1) return c.json({ error: 'Poll is closed' }, 409);

  const body = await c.req.json<{ optionIds?: string[]; optionId?: string }>();
  const optionIds = body.optionIds ?? (body.optionId ? [body.optionId] : []);
  if (optionIds.length === 0) {
    return c.json({ error: 'At least one optionId is required' }, 400);
  }
  if (poll.allow_multiple === 0 && optionIds.length > 1) {
    return c.json({ error: 'This poll allows only a single choice' }, 400);
  }

  await c.env.DB.prepare('DELETE FROM poll_votes WHERE poll_id = ? AND user_id = ?')
    .bind(pollId, user.id)
    .run();

  for (const optionId of optionIds) {
    await c.env.DB.prepare(
      'INSERT INTO poll_votes (id, poll_id, option_id, user_id) VALUES (?, ?, ?, ?)',
    )
      .bind(crypto.randomUUID(), pollId, optionId, user.id)
      .run();
  }

  return c.json({ ok: true });
});

pollRoutes.post('/:id/polls/:pollId/close', async (c) => {
  const user = c.get('user');
  const chitId = c.req.param('id');
  const pollId = c.req.param('pollId');

  const adminOrCreator = await c.env.DB.prepare(
    `SELECT p.id FROM polls p
     JOIN chit_members cm ON cm.chit_id = p.chit_id AND cm.user_id = ?
     WHERE p.id = ? AND p.chit_id = ? AND (p.created_by = ? OR cm.role = 'ADMIN')`,
  )
    .bind(user.id, pollId, chitId, user.id)
    .first();

  if (!adminOrCreator) return c.json({ error: 'Forbidden' }, 403);

  await c.env.DB.prepare('UPDATE polls SET is_closed = 1 WHERE id = ?').bind(pollId).run();
  return c.json({ ok: true });
});
