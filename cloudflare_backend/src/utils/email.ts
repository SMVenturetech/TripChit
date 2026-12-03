import { AppBindings } from '../types';

export interface EmailPayload {
  to: string;
  subject: string;
  html: string;
}

export async function sendEmailViaResend(
  env: AppBindings,
  payload: EmailPayload,
): Promise<{ sent: boolean; providerId?: string; error?: string }> {
  if (!env.RESEND_API_KEY) {
    console.log(
      JSON.stringify({
        message: 'Resend API key not configured; skipping email send',
        to: payload.to,
        subject: payload.subject,
      }),
    );
    return { sent: false, error: 'RESEND_API_KEY not configured' };
  }

  const res = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${env.RESEND_API_KEY}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from: env.FROM_EMAIL || 'TripChit <onboarding@resend.dev>',
      to: [payload.to],
      subject: payload.subject,
      html: payload.html,
    }),
  });

  if (!res.ok) {
    const errText = await res.text();
    console.error(
      JSON.stringify({
        message: 'Resend email failed',
        status: res.status,
        error: errText,
      }),
    );
    return { sent: false, error: errText };
  }

  const data = (await res.json()) as { id?: string };
  return { sent: true, providerId: data.id };
}

export function buildOtpEmailHtml(otp: string, appName = 'TripChit'): string {
  return `
  <div style="font-family:Inter,system-ui,sans-serif;background:#0F172A;color:#F8FAFC;padding:32px;border-radius:16px;max-width:480px;margin:auto;">
    <div style="display:inline-block;background:#10B981;color:#052E16;font-weight:700;padding:6px 12px;border-radius:999px;font-size:12px;">
      ${appName}
    </div>
    <h2 style="margin:16px 0 8px;font-size:22px;color:#FFFFFF;">Your login verification code</h2>
    <p style="color:#CBD5E1;font-size:14px;line-height:1.5;">
      Enter this one-time code to sign in to your TripChit squad pot. It expires in 10 minutes.
    </p>
    <div style="margin:24px 0;padding:18px;background:#1E293B;border:1px solid #334155;border-radius:12px;text-align:center;font-size:32px;letter-spacing:8px;font-weight:800;color:#34D399;">
      ${otp}
    </div>
    <p style="color:#64748B;font-size:12px;">If you did not request this code, you can safely ignore this email.</p>
  </div>`;
}

export function buildReminderEmailHtml(params: {
  memberName: string;
  chitName: string;
  monthLabel: string;
  amount: number;
  lateFee: number;
  upiId: string;
}): string {
  const total = params.amount + params.lateFee;
  return `
  <div style="font-family:Inter,system-ui,sans-serif;background:#F8FAFC;color:#0F172A;padding:28px;border-radius:16px;max-width:520px;margin:auto;border:1px solid #E2E8F0;">
    <span style="background:#D1FAE5;color:#065F46;padding:4px 10px;border-radius:999px;font-size:12px;font-weight:700;">
      TripChit Weekly Reminder
    </span>
    <h2 style="margin:14px 0 8px;">Hi ${params.memberName}, your ${params.monthLabel} installment is due</h2>
    <p style="color:#475569;font-size:14px;line-height:1.5;">
      Squad: <strong>${params.chitName}</strong><br/>
      Base Installment: <strong>₹${params.amount.toLocaleString('en-IN')}</strong><br/>
      ${params.lateFee > 0 ? `Late Fee (to Party Fund): <strong style="color:#B45309;">₹${params.lateFee.toLocaleString('en-IN')}</strong><br/>` : ''}
      Total Payable: <strong style="color:#059669;">₹${total.toLocaleString('en-IN')}</strong>
    </p>
    <p style="color:#334155;font-size:13px;background:#F1F5F9;padding:12px;border-radius:10px;">
      Pay via UPI to <strong>${params.upiId}</strong> and upload your UTR + screenshot inside TripChit.
    </p>
  </div>`;
}
