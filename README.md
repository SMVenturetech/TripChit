# TripChit

**TripChit** is a grouped travel chit fund & squad pot tracker built with **Flutter + Riverpod + `AppPalette` (Emerald/Slate Light & Dark)**, a **Cloudflare Workers + D1 + Resend OTP + Weekly Cron** backend, **GitHub Actions** CI/CD workflows, and an interactive browser preview in [`prototype/index.html`](prototype/index.html).

## Core Flow

1. **Grouped Home & Dues Banner**:
   - Personal dues banner at the top (*No past dues • Current month pending* or *All dues paid*).
   - Each Trip Chit appears as a group card (*Goa Trip*, *Mumbai Trip*) with **Total Collected / Planned Target**, **% progress**, and **Party Fund**.
2. **Minimal Create → Dynamic Target Calculator → Initial Plan Poll → Admin Lock**:
   - **Create Trip Chit**: Enter Trip Name, Destination, and Squad Member Emails.
   - **Target Calculator & Plan Poll**: Plan Squad Size, Chit Duration (13M or custom), Monthly Installment, and Start Month (`Sep-26`, etc.), then click **Create Plan Poll** (*"Let's fix this way? X members • Y months • ₹Z/mo"* with Creator auto-approved).
   - **Admin Lock**: Once members agree, Admin locks the plan — Target Calculator becomes read-only and the **Pot & Matrix** activates.
3. **Pot Ledger, Date Matrix & Late-Joiner Upfront Catch-Up**:
   - Calendar month columns (**Sep-26**, **Oct-26**, **Nov-26**, **Dec-26**, ...) with UPI deep link (`upi://pay`), QR/Copy fallback, UTR + screenshot upload, and 1-tap WhatsApp (`wa.me`) reminders.
   - **Late Joiners**: Adding a member after the chit has started lets them pay missed past months upfront in one transaction, displaying **`✓↑` (Upfront)** in the Matrix.
4. **Inline Admin Verify & Multi-Admin (`N-of-M`) Approvals**:
   - **Admin Payment Verification** sits right on top of the **Verify & Approvals** tab, followed by **Request Withdrawal / Spend** and the **Approval Queue**.
5. **Deals Search & Profile**:
   - **Deals** tab supports Hotel/Destination, Check-in/Check-out Dates, Guests, and Rooms search (`/api/deals`).
   - **Profile** tab manages Name, WhatsApp Phone, personal UPI ID, Theme mode, API URL, and Sign out.

## Browser Prototype Preview
Open `prototype/index.html` in any browser to test creating a trip, running the Target Calculator + Plan Poll, locking the plan, adding a late joiner with upfront catch-up, inline Admin Verify, Multi-Admin approvals, Deals search, and Profile.
