# Integrations

KBI works fully without any third-party credentials. Each integration below is optional and degrades safely.

## AI assistant (Groq or any OpenAI-compatible API)

```env
AI_PROVIDER=groq
GROQ_API_KEY=...            # from console.groq.com — server-side only
GROQ_MODEL=...              # a model id currently listed by Groq (none is hardcoded)
AI_BUSINESS_ENABLED=true
AI_DEMO_ENABLED=true
# optional fallback
AI_FALLBACK_PROVIDER=ai_fallback
AI_FALLBACK_BASE_URL=https://.../v1
AI_FALLBACK_API_KEY=...
AI_FALLBACK_MODEL=...
```

After setting these, go to **Admin → AI → Verify model with provider**. KBI calls `GET /models` and confirms your model id is listed.

**How it stays safe:**
- **Whitelisted tools only.** The model can only call `sales_summary`, `expense_summary`, `top_products`, `low_stock`, `restock_suggestions`, `customer_debts` and `recent_orders` (`app/Services/Ai/Tools.php`). Each returns small, pre-formatted aggregates scoped to the signed-in user's business and branches. No SQL is exposed, and unknown tools are refused.
- **Read-only.** The model cannot change data, and the system prompt forbids claiming that an action was performed.
- **Sample data only in the demo.** The public demo uses `DemoBusinessData`, a fixed sample dataset.
- **Usage controls:**
  - Usage is recorded in `ai_usage_records` (tokens, status, latency only; no message content).
  - The monthly limit per business comes from the plan entitlement `ai_messages_per_month`.
- **Graceful degradation.** Timeouts are 20 s, with 2 retries on connection or 5xx errors. If the provider fails or isn't configured, `OfflineResponder` answers from the same tools, in Khmer or English.

**Data sent to the provider:** the user's question, the last 8 messages, and tool results (business name and aggregated figures). Make sure your provider agreement allows this.

## Telegram (per business)

Each business sets its own bot under **Settings → Notifications**. Nothing is shared between merchants.
1. Create a bot with @BotFather and copy its token. It is stored encrypted.
2. Add the bot to your group and paste the chat id (e.g. `-1001234567890`).
3. Tick "Telegram alerts for new orders", then use **Send test**.

New QR and online orders are sent by the queued `NotifyNewOrder` listener, so a worker must be running.

## Payments

| Method | Status in KBI |
|---|---|
| Cash, card (terminal) | Recorded and verified by the staff member who took the payment. |
| Bank transfer | Recorded as verified only with a transfer reference. A reference can't be reused. |
| KHQR / Bakong | Settings store the Bakong account id and merchant name. Payments are created as **pending**. Staff with `payments.verify` confirm them on the order page with the bank or Bakong reference, after checking their banking app. **No automatic verification, and no dynamic KHQR generation.** |
| ABA PayWay | Settings store the merchant id and API key (encrypted). Payments behave like KHQR, *pending* until manually verified. **The webhook/API integration is not implemented.** |

To add automatic verification, implement a provider webhook route that:
- verifies the provider's signature with credentials from the merchant's settings;
- looks up the pending `Payment` by provider reference;
- calls the same logic as `PaymentService::verifyManually()`, with `verification = provider_webhook`.

Never mark a payment as paid from the browser.

## Mail

Mail is needed for staff invitations and password resets; configure SMTP or any Laravel mailer in `.env`. Invitation links can also be copied from **Team → Invite** and sent over Telegram.

## Realtime (Laravel Reverb)

```env
BROADCAST_CONNECTION=reverb
REVERB_APP_ID=... REVERB_APP_KEY=... REVERB_APP_SECRET=...
REVERB_HOST=your-domain REVERB_PORT=443 REVERB_SCHEME=https
```

Run `php artisan reverb:start` and rebuild the assets (`npm run build`), so that `VITE_REVERB_*` reaches the browser.

**How it behaves:**
- **Events:** `order.placed` and `order.status` are broadcast on the private channel `business.{id}.orders`, after the database commit and with no customer details.
- **Polling fallback:** the kitchen display polls every 10 s and the orders list every 15 s regardless. Realtime only makes updates instant, and polling also recovers anything missed while offline.
- **On-demand loading:** the websocket client is lazy-loaded, so public pages never download it.

## Storage (S3-compatible)

Product photos and logos use the `public` disk; receipts and APKs use the private `local` disk.

To use object storage:
1. Configure an `s3` disk (Cloudflare R2, Wasabi, DigitalOcean Spaces, AWS).
2. Point `public` at a public bucket.
3. Keep private files in a **private** bucket, served only through KBI's authorised routes.
