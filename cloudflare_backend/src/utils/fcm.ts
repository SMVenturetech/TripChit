import { AppBindings } from '../types';

export interface FcmPushPayload {
  tokens: string[];
  title: string;
  body: string;
  data?: Record<string, string>;
}

/**
 * Dispatches FCM push notifications via HTTP v1 (if FCM_PROJECT_ID + FCM_BEARER_TOKEN are provided)
 * or legacy endpoint fallback (FCM_SERVER_KEY). Gracefully skips if no FCM credentials are configured.
 */
export async function sendFcmPush(
  env: AppBindings,
  payload: FcmPushPayload,
): Promise<{ sentCount: number; skipped: boolean }> {
  if (payload.tokens.length === 0) {
    return { sentCount: 0, skipped: true };
  }

  if (env.FCM_PROJECT_ID && env.FCM_BEARER_TOKEN) {
    let sentCount = 0;
    const url = `https://fcm.googleapis.com/v1/projects/${env.FCM_PROJECT_ID}/messages:send`;
    for (const token of payload.tokens) {
      const res = await fetch(url, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${env.FCM_BEARER_TOKEN}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token,
            notification: { title: payload.title, body: payload.body },
            data: payload.data ?? {},
          },
        }),
      });
      if (res.ok) sentCount++;
    }
    return { sentCount, skipped: false };
  }

  if (env.FCM_SERVER_KEY) {
    const res = await fetch('https://fcm.googleapis.com/fcm/send', {
      method: 'POST',
      headers: {
        Authorization: `key=${env.FCM_SERVER_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        registration_ids: payload.tokens,
        notification: { title: payload.title, body: payload.body },
        data: payload.data ?? {},
      }),
    });
    if (res.ok) {
      return { sentCount: payload.tokens.length, skipped: false };
    }
    return { sentCount: 0, skipped: false };
  }

  console.log(
    JSON.stringify({
      message: 'FCM credentials not configured; push hook logged',
      tokenCount: payload.tokens.length,
      title: payload.title,
    }),
  );
  return { sentCount: 0, skipped: true };
}
