#!/usr/bin/env bash
# ==============================================================================
# KBI — One-Command Full Platform Host
# Runs & hosts everything in one command:
#   • KBI Laravel Website, Owner Portal, Admin, Digital Menu & Online Store
#   • KBI Telegram Owner Bot (@kbi_official_bot) & Customer Display Bot (@kbi_Miniapp_bot)
#   • Any connected custom @BotFather business bots
#   • Laravel Queue Worker (background notifications & jobs)
#   • Public HTTPS via Cloudflare Tunnel (or custom --url)
#   • Optional Docker services (--with-docker: MySQL, phpMyAdmin, kbi-api, kbi-ai)
#
# Usage:
#   ./host.sh                        # Start everything + free HTTPS Cloudflare tunnel
#   ./host.sh --build                # Force Vite frontend rebuild first
#   ./host.sh --with-docker          # Also start Docker stack (MySQL, AI Studio, Node API)
#   ./host.sh --url https://my.site  # Use your own HTTPS domain (skip quick tunnel)
#   ./host.sh --no-tunnel            # Localhost only (http://127.0.0.1:8090)
#   ./host.sh --port 8090            # Custom local PHP port
# ==============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
KBI_DIR="$ROOT_DIR/kbi"
PORT="${KBI_PORT:-8090}"
FORCE_BUILD=0
WITH_DOCKER=0
NO_TUNNEL=0
CUSTOM_URL="${KBI_PUBLIC_URL:-}"
PING_ADMIN=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --port)
            PORT="${2:?Missing value for --port}"
            shift 2
            ;;
        --url)
            CUSTOM_URL="${2:?Missing value for --url}"
            shift 2
            ;;
        --build)
            FORCE_BUILD=1
            shift
            ;;
        --with-docker)
            WITH_DOCKER=1
            shift
            ;;
        --no-tunnel)
            NO_TUNNEL=1
            shift
            ;;
        --ping-admin)
            PING_ADMIN=1
            shift
            ;;
        -h|--help)
            sed -n '2,19p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $1 (use --help)" >&2
            exit 1
            ;;
    esac
done

# Ensure required tools exist
for bin in php composer; do
    if ! command -v "$bin" >/dev/null 2>&1; then
        echo "❌ Missing required command: $bin" >&2
        exit 1
    fi
done

if [[ ! -d "$KBI_DIR" ]]; then
    echo "❌ KBI directory not found at $KBI_DIR" >&2
    exit 1
fi

PIDS=()
TUNNEL_LOG="/tmp/kbi-host-tunnel.log"
SERVER_LOG="/tmp/kbi-host-php.log"
QUEUE_LOG="/tmp/kbi-host-queue.log"

cleanup() {
    echo ""
    echo "Stopping KBI services..."
    for pid in "${PIDS[@]:-}"; do
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
        fi
    done
    wait 2>/dev/null || true
    echo "Stopped cleanly."
}
trap cleanup EXIT INT TERM

echo "🇰🇭 KBI — Starting Full Platform Host"
echo "────────────────────────────────────────────────────────"

# 1. Optional Docker stack (MySQL, phpMyAdmin, Node API, Python AI Studio)
if [[ "$WITH_DOCKER" -eq 1 ]]; then
    if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
        echo "• Starting Docker services (MySQL, phpMyAdmin, kbi-api, kbi-ai)..."
        (cd "$ROOT_DIR" && docker compose up -d)
    else
        echo "⚠️  Docker is not running — skipping Docker stack."
    fi
fi

cd "$KBI_DIR"

# 2. Ensure .env, storage link, migrations, seed data & built Vite assets
if [[ ! -f ".env" ]]; then
    cp .env.example .env
    php artisan key:generate --force
fi

rm -f public/hot

if [[ ! -L "public/storage" ]]; then
    php artisan storage:link --quiet || true
fi

echo "• Running database migrations & reference data..."
php artisan migrate --force --quiet
php artisan db:seed --class=ReferenceDataSeeder --force --quiet

if [[ "$FORCE_BUILD" -eq 1 || ! -f "public/build/manifest.json" ]]; then
    if command -v npm >/dev/null 2>&1; then
        echo "• Building frontend assets (Vite)..."
        npm run build --silent
    else
        echo "⚠️  npm not found — using existing public/build assets."
    fi
fi

# 3. Free local port if an old KBI PHP server is still running on it
if command -v lsof >/dev/null 2>&1; then
    OLD_PIDS=$(lsof -ti "tcp:${PORT}" -sTCP:LISTEN 2>/dev/null || true)
    if [[ -n "$OLD_PIDS" ]]; then
        echo "• Stopping previous listener on port ${PORT}..."
        kill $OLD_PIDS 2>/dev/null || true
        sleep 1
    fi
fi

# 4. Determine Public HTTPS URL (Cloudflare Quick Tunnel, Custom URL, or Localhost)
PUBLIC_URL="http://127.0.0.1:${PORT}"

if [[ -n "$CUSTOM_URL" ]]; then
    PUBLIC_URL="${CUSTOM_URL%/}"
    echo "• Using custom public URL: ${PUBLIC_URL}"
elif [[ "$NO_TUNNEL" -eq 0 ]]; then
    if command -v cloudflared >/dev/null 2>&1; then
        echo "• Starting Cloudflare HTTPS tunnel → http://127.0.0.1:${PORT}..."
        rm -f "$TUNNEL_LOG"
        cloudflared tunnel --no-autoupdate --url "http://127.0.0.1:${PORT}" --logfile "$TUNNEL_LOG" --loglevel info >/dev/null 2>&1 &
        PIDS+=($!)

        TUNNEL_URL=""
        for _ in $(seq 1 40); do
            if [[ -f "$TUNNEL_LOG" ]]; then
                TUNNEL_URL=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$TUNNEL_LOG" | head -n 1 || true)
                if [[ -n "$TUNNEL_URL" ]]; then
                    break
                fi
            fi
            sleep 0.5
        done

        if [[ -z "$TUNNEL_URL" ]]; then
            echo "❌ Failed to obtain Cloudflare tunnel URL. Check $TUNNEL_LOG" >&2
            exit 1
        fi
        PUBLIC_URL="$TUNNEL_URL"
    else
        echo "⚠️  cloudflared not installed (brew install cloudflared) — running on localhost only."
    fi
fi

# 5. Sync APP_URL & TRUSTED_PROXIES in kbi/.env BEFORE starting PHP server
php -r '
$url = $argv[1];
$envPath = __DIR__ . "/.env";
$env = file_get_contents($envPath);
$updates = [
    "APP_URL" => $url,
    "TRUSTED_PROXIES" => "127.0.0.1,::1",
];
foreach ($updates as $k => $v) {
    if (preg_match("/^{$k}=.*$/m", $env)) {
        $env = preg_replace("/^{$k}=.*$/m", "{$k}={$v}", $env, 1);
    } else {
        $env = rtrim($env) . "\n{$k}={$v}\n";
    }
}
file_put_contents($envPath, $env);
' "$PUBLIC_URL"

php artisan config:clear --quiet

# 6. Start Laravel PHP server + Queue worker
echo "• Starting KBI Laravel server on http://127.0.0.1:${PORT}..."
php artisan serve --host=127.0.0.1 --port="$PORT" --no-reload >"$SERVER_LOG" 2>&1 &
PIDS+=($!)

echo "• Starting Laravel queue worker..."
php artisan queue:work --tries=3 --sleep=2 --timeout=60 >"$QUEUE_LOG" 2>&1 &
PIDS+=($!)

# Wait until local server responds 200 on /up
READY=0
for _ in $(seq 1 30); do
    if curl -fsS "http://127.0.0.1:${PORT}/up" >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 0.4
done
if [[ "$READY" -ne 1 ]]; then
    echo "❌ Laravel server did not become ready. Check $SERVER_LOG" >&2
    exit 1
fi

# If using HTTPS tunnel, wait until public DNS/edge routing actually returns 200
if [[ "$PUBLIC_URL" == https://* ]]; then
    echo "• Waiting for HTTPS edge routing (${PUBLIC_URL})..."
    TUNNEL_READY=0
    for _ in $(seq 1 60); do
        if curl -fsS "${PUBLIC_URL}/up" >/dev/null 2>&1; then
            TUNNEL_READY=1
            break
        fi
        sleep 0.5
    done
    if [[ "$TUNNEL_READY" -ne 1 ]]; then
        echo "⚠️  Tunnel URL took longer than expected to propagate — Telegram webhook sync may retry."
    fi
fi

# 7. Sync Telegram Bots (Owner Bot + Customer Display Bot + Custom Shop Bots + In-Place Button Refresh)
BOT_USER=$(grep -E '^TELEGRAM_BOT_USERNAME=' .env | cut -d= -f2- | tr -d '\r' || true)
DISPLAY_USER=$(grep -E '^TELEGRAM_DISPLAY_BOT_USERNAME=' .env | cut -d= -f2- | tr -d '\r' || true)
BOT_TOKEN=$(grep -E '^TELEGRAM_BOT_TOKEN=' .env | cut -d= -f2- | tr -d '\r' || true)

if [[ -n "$BOT_TOKEN" ]]; then
    echo "• Syncing Telegram bots, webhooks, menu buttons & chat links..."
    SYNC_OK=0
    for attempt in 1 2; do
        if [[ "$PING_ADMIN" -eq 1 && "$attempt" -eq 1 ]]; then
            if php artisan kbi:telegram-setup --ping-admin; then
                SYNC_OK=1
                break
            fi
        else
            if php artisan kbi:telegram-setup; then
                SYNC_OK=1
                break
            fi
        fi
        echo "  Retrying Telegram webhook sync in 3s..."
        sleep 3
    done
    if [[ "$SYNC_OK" -ne 1 ]]; then
        echo "⚠️  Telegram sync reported an error — check network connectivity."
    fi
fi

# 8. Clean live summary
IS_EPHEMERAL=0
if [[ "$PUBLIC_URL" == https://*.trycloudflare.com || "$PUBLIC_URL" == http://127.0.0.1* || "$PUBLIC_URL" == http://localhost* ]]; then
    IS_EPHEMERAL=1
fi

echo ""
echo "════════════════════════════════════════════════════════"
echo "✅ KBI Platform is LIVE"
echo "════════════════════════════════════════════════════════"
echo "  Website & Portal:   ${PUBLIC_URL}"
echo "  Owner Dashboard:    ${PUBLIC_URL}/app"
echo "  Digital Menu:       ${PUBLIC_URL}/m/sokha-cafe"
echo "  Online Store:       ${PUBLIC_URL}/store/sokha-cafe"
echo "  Mini App Launcher:  ${PUBLIC_URL}/tg/launch"
if [[ -n "$BOT_USER" ]]; then
    echo "  Owner Bot:          https://t.me/${BOT_USER}"
fi
if [[ -n "$DISPLAY_USER" ]]; then
    echo "  Customer Shop Bot:  https://t.me/${DISPLAY_USER}"
    if [[ "$IS_EPHEMERAL" -eq 1 && "$PUBLIC_URL" == https://* ]]; then
        echo "  Direct Shop Link:   ${PUBLIC_URL}/tg/shop/sokha-cafe"
    elif [[ "$IS_EPHEMERAL" -eq 1 ]]; then
        echo "  Demo Shop Link:     https://t.me/${DISPLAY_USER}?start=shop_sokha-cafe"
    else
        echo "  Direct Shop Link:   https://t.me/${DISPLAY_USER}?startapp=shop_sokha-cafe"
    fi
fi
if [[ "$WITH_DOCKER" -eq 1 ]]; then
    echo "  Docker AI Studio:   http://localhost:8765"
    echo "  Docker Node API:    http://localhost:4000"
    echo "  phpMyAdmin:         http://localhost:8082"
fi
echo "────────────────────────────────────────────────────────"
echo "  Logs:   $SERVER_LOG"
echo "          $QUEUE_LOG"
if [[ "$PUBLIC_URL" == https://*.trycloudflare.com ]]; then
    echo "          $TUNNEL_LOG"
    echo ""
    echo "  Quick Tunnel Testing Mode (Non-Fixed Direct Link):"
    echo "    • Shop links use the live tunnel URL (${PUBLIC_URL}/tg/shop/<slug>)"
    echo "      so customers open directly in 1 tap (no Start click) during testing."
    echo "    • Both bot webhooks, bottom Menu Buttons, and open chat links/buttons"
    echo "      auto-refresh to the new tunnel URL on every ./host.sh restart."
    echo "    • When you move to a permanent domain (--url https://yourdomain.com),"
    echo "      shop links automatically become fixed: https://t.me/${DISPLAY_USER}?startapp=shop_<slug>"
fi
echo ""
echo "  Press Ctrl+C to stop all services cleanly."
echo "════════════════════════════════════════════════════════"

wait
