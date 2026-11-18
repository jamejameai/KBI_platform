# Operations: deploy, back up, restore, secure

## 1. Server requirements

- **PHP 8.3+:** with `pdo_mysql`, `gd` (WebP), `intl`, `mbstring`, `zip` and `redis` (or use the database cache/queue).
- **MySQL 8:** `utf8mb4`, `utf8mb4_unicode_ci`.
- **Redis:** recommended for cache, queue and sessions.
- **Node 20+:** at build time only.
- **HTTPS reverse proxy:** nginx/Caddy with TLS. KBI assumes HTTPS in production: secure cookies, HSTS, and `URL::forceScheme('https')`.

## 2. First deployment

```bash
git clone … && cd kbi
composer install --no-dev --optimize-autoloader
cp .env.example .env && php artisan key:generate     # fill DB, mail, Redis, Reverb, AI
npm ci && npm run build
php artisan migrate --force
php artisan db:seed --class='Database\Seeders\ReferenceDataSeeder' --force   # business types, plans, CMS — no demo data
php artisan storage:link
php artisan kbi:create-admin owner@yourcompany.com   # prompts for a password (or prints a generated one once)
php artisan config:cache && php artisan route:cache && php artisan view:cache && php artisan event:cache
```

There is **no default admin account or password**. `DemoSeeder` refuses to run when `APP_ENV=production`.

Point the web root at `kbi/public`, and proxy websockets to Reverb if you use it.

## 3. Processes (supervisor or systemd)

| Process | Command | Why |
|---|---|---|
| Queue worker | `php artisan queue:work redis --tries=3 --max-time=3600` | Telegram and in-app order alerts, broadcasts |
| Scheduler | cron `* * * * * php /srv/kbi/artisan schedule:run` | `kbi:expire-subscriptions` (hourly), pruning failed jobs |
| Reverb (optional) | `php artisan reverb:start --host=0.0.0.0 --port=8080` | Instant kitchen and order updates; without it, screens poll every 10–15 s |

Restart workers on each deploy with `php artisan queue:restart`.

## 4. Updating

```bash
php artisan down
git pull && composer install --no-dev -o && npm ci && npm run build
php artisan migrate --force
php artisan optimize:clear && php artisan config:cache && php artisan route:cache && php artisan view:cache
php artisan queue:restart && php artisan up
```

## 5. Backups

| What | How | Frequency |
|---|---|---|
| MySQL | `mysqldump --single-transaction --routines --default-character-set=utf8mb4 kbi \| gzip > kbi-$(date +%F-%H%M).sql.gz` | At least daily, plus binlog for point-in-time recovery |
| Private files `storage/app/private` (expense receipts, APKs) | rsync or versioned object storage | Daily |
| Public files `storage/app/public` (product photos, logos) | Same | Daily |
| `.env` (holds `APP_KEY`) | Secret manager, never in Git | On change |

**`APP_KEY` is critical.** Telegram bot tokens and PayWay keys are stored encrypted with it. Losing it means re-entering those secrets.

Keep at least 30 days of backups, store one copy off-site, and encrypt backups at rest.

## 6. Restore (test this quarterly)

```bash
php artisan down
gunzip < kbi-YYYY-MM-DD-HHMM.sql.gz | mysql --default-character-set=utf8mb4 kbi
rsync -a backup/storage/app/ storage/app/
php artisan migrate --force          # applies any migrations newer than the backup
php artisan optimize:clear && php artisan up
```

Verify the restore by logging in as an owner and checking that dashboard totals match. This query must return `0`:

```sql
SELECT COUNT(*) FROM stock_levels sl
WHERE sl.quantity <> (SELECT COALESCE(SUM(quantity),0) FROM inventory_movements m
  WHERE m.branch_id = sl.branch_id AND m.product_variant_id = sl.product_variant_id);
```

## 7. Logging & monitoring

- Logs go to `storage/logs` (daily). AI and Telegram failures log only the provider and error class, never prompts or business figures.
- **Admin → Overview** shows the health of the database, storage, queue (failed jobs), realtime, AI, mail and debug mode.
- **Admin → Audit log** lists platform actions and security events (logins, failed logins, lockouts).

## 8. Security checklist

**Configuration**
- [ ] `APP_ENV=production` and `APP_DEBUG=false`.
- [ ] HTTPS everywhere; `SESSION_SECURE_COOKIE=true`; `SESSION_ENCRYPT=true`; `TRUSTED_PROXIES` set to your proxy only.
- [ ] `.env` is not web-readable and not in Git. No secrets appear in the frontend build (only public `VITE_REVERB_*` values).
- [ ] The database user has privileges on the `kbi` schema only.

**Access**
- [ ] The first admin was created with `kbi:create-admin`. Use `super_admin` sparingly; support staff use the `support` role.
- [ ] `storage/app/private` is outside the web root. Receipts and APKs are only served through authorised routes.

**Built-in protections (verified by tests)**
- [ ] Rate limits: login (5 per email+IP), registration, password reset, contact form, public orders (6/min/IP), AI demo (6/min, 60/day per IP, plus a global daily cap).
- [ ] Tenant isolation: middleware, global scope, per-component permission re-checks, explicit `business_id` on public pages, and broadcast channel authorisation.
- [ ] Passwords use bcrypt with a minimum of 10 characters, letters and numbers, and an `uncompromised()` check in production. Reset tokens are single-use. Invitation tokens are stored only as SHA-256 hashes.
- [ ] Uploads are validated by MIME type and size. Images are re-encoded (stripping metadata). APKs must be ZIPs containing `AndroidManifest.xml`.
- [ ] Headers: `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`, and HSTS on HTTPS.
- [ ] CSRF is enabled on every form and Livewire request.

**Not yet done**
- [ ] A Content-Security-Policy is not set. Alpine/Livewire need `'unsafe-eval'`; add a CSP at the proxy after auditing scripts.
