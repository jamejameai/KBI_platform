#!/usr/bin/env bash
# ==============================================================================
# KBI — One-Command Team Pull & Fast Sync
# Safely pulls the latest team updates from GitHub and syncs only what changed
# so everyone can continue working immediately with zero broken setup:
#   • Protects local secrets (kbi/.env, .env.local) from being overwritten
#   • Safely stashes & restores your local uncommitted work during pull
#   • Auto-runs Laravel Composer, Vite build, DB migrations & cache clear
#   • Auto-runs Flutter `flutter pub get` when pubspec changes
#   • Auto-syncs Node `mysql_api` dependencies when package.json changes
#
# Usage:
#   ./pull.sh                  # Pull latest on current branch + fast smart sync
#   ./pull.sh main             # Pull latest from a specific branch (e.g. main)
#   ./pull.sh --full           # Pull + force full rebuild (composer, npm, migrate, flutter)
#   ./pull.sh --host           # Pull + immediately start ./host.sh afterwards
#   ./pull.sh --dry-run        # Preview incoming commits without changing files
#   ./pull.sh --no-sync        # Git pull only (skip dependency/migration sync)
#   ./pull.sh -h | --help      # Show this help message
# ==============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
KBI_DIR="$ROOT_DIR/kbi"
MYSQL_API_DIR="$ROOT_DIR/mysql_api"

REMOTE="${KBI_GIT_REMOTE:-origin}"
TARGET_BRANCH=""
FULL_SYNC=0
NO_SYNC=0
DRY_RUN=0
START_HOST=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --branch|-b)
            TARGET_BRANCH="${2:?Missing branch name for $1}"
            shift 2
            ;;
        --remote|-r)
            REMOTE="${2:?Missing remote name for $1}"
            shift 2
            ;;
        --full)
            FULL_SYNC=1
            shift
            ;;
        --no-sync)
            NO_SYNC=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --host)
            START_HOST=1
            shift
            ;;
        -h|--help)
            sed -n '2,20p' "$0"
            exit 0
            ;;
        -*)
            echo "❌ Unknown option: $1 (use ./pull.sh --help)" >&2
            exit 1
            ;;
        *)
            if [[ -z "$TARGET_BRANCH" ]]; then
                TARGET_BRANCH="$1"
                shift
            else
                echo "❌ Unexpected argument: $1 (use ./pull.sh --help)" >&2
                exit 1
            fi
            ;;
    esac
done

cd "$ROOT_DIR"

if ! command -v git >/dev/null 2>&1; then
    echo "❌ git is not installed." >&2
    exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "❌ $ROOT_DIR is not a git repository." >&2
    exit 1
fi

CURRENT_BRANCH="$(git symbolic-ref --short HEAD 2>/dev/null || true)"
if [[ -z "$CURRENT_BRANCH" ]]; then
    echo "❌ Detached HEAD state detected. Run 'git checkout main' first." >&2
    exit 1
fi

if [[ -z "$TARGET_BRANCH" ]]; then
    TARGET_BRANCH="$CURRENT_BRANCH"
fi

echo "🇰🇭 KBI Team Pull — ${REMOTE}/${TARGET_BRANCH}"
echo "────────────────────────────────────────────────────────"

# 1. Fetch latest metadata from remote
echo "• Fetching latest commits from ${REMOTE}..."
git fetch "$REMOTE" --prune

if ! git show-ref --verify --quiet "refs/remotes/${REMOTE}/${TARGET_BRANCH}"; then
    echo "❌ Remote branch '${REMOTE}/${TARGET_BRANCH}' does not exist." >&2
    exit 1
fi

OLD_HEAD="$(git rev-parse HEAD)"
REMOTE_HEAD="$(git rev-parse "${REMOTE}/${TARGET_BRANCH}")"
INCOMING_COUNT="$(git rev-list --count "${OLD_HEAD}..${REMOTE_HEAD}" 2>/dev/null || echo 0)"

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo ""
    echo "  Current branch: ${CURRENT_BRANCH} ($(git rev-parse --short HEAD))"
    echo "  Target remote:  ${REMOTE}/${TARGET_BRANCH} ($(git rev-parse --short "$REMOTE_HEAD"))"
    echo "  Incoming:       ${INCOMING_COUNT} commit(s)"
    if [[ "$INCOMING_COUNT" -gt 0 ]]; then
        echo ""
        git log --oneline --decorate "${OLD_HEAD}..${REMOTE_HEAD}"
    else
        echo "  Already up to date."
    fi
    exit 0
fi

# 2. Protect local kbi/.env (tracked in older history, holds each dev's local tokens/APP_URL)
ENV_BACKUP=""
if [[ -f "$KBI_DIR/.env" ]]; then
    ENV_BACKUP="$(mktemp /tmp/kbi-env-backup.XXXXXX)"
    cp "$KBI_DIR/.env" "$ENV_BACKUP"
fi

restore_env() {
    if [[ -n "$ENV_BACKUP" && -f "$ENV_BACKUP" ]]; then
        cp "$ENV_BACKUP" "$KBI_DIR/.env"
        rm -f "$ENV_BACKUP"
        ENV_BACKUP=""
    fi
}
trap restore_env EXIT

# 3. Safely stash any local uncommitted tracked/untracked work before pulling
STASH_CREATED=0
STASH_MSG="kbi-pull-auto-$(date +%Y%m%d-%H%M%S)"

# Check for dirty working tree (ignoring kbi/.env since we backed it up separately)
if [[ -n "$ENV_BACKUP" ]]; then
    git checkout -- kbi/.env 2>/dev/null || true
fi

if [[ -n "$(git status --porcelain)" ]]; then
    echo "• Saving your local uncommitted changes temporarily..."
    git stash push --include-untracked -m "$STASH_MSG" >/dev/null
    STASH_CREATED=1
fi

# 4. Switch branch if requested, then pull cleanly with rebase
if [[ "$TARGET_BRANCH" != "$CURRENT_BRANCH" ]]; then
    echo "• Switching branch: ${CURRENT_BRANCH} → ${TARGET_BRANCH}..."
    if git show-ref --verify --quiet "refs/heads/${TARGET_BRANCH}"; then
        git checkout "$TARGET_BRANCH"
    else
        git checkout -b "$TARGET_BRANCH" "${REMOTE}/${TARGET_BRANCH}"
    fi
    OLD_HEAD="$(git rev-parse HEAD)"
fi

echo "• Pulling latest code from ${REMOTE}/${TARGET_BRANCH}..."
if ! git pull --rebase "$REMOTE" "$TARGET_BRANCH"; then
    echo "" >&2
    echo "❌ Pull hit a rebase conflict. Your code is safe:" >&2
    echo "   1. Fix conflicted files, then run: git rebase --continue" >&2
    echo "   2. Or abort safely with:           git rebase --abort" >&2
    if [[ "$STASH_CREATED" -eq 1 ]]; then
        echo "   3. Restore your stashed work:      git stash pop" >&2
    fi
    restore_env
    exit 1
fi

NEW_HEAD="$(git rev-parse HEAD)"

# 5. Restore local stashed changes & protected kbi/.env
if [[ "$STASH_CREATED" -eq 1 ]]; then
    echo "• Restoring your local uncommitted changes..."
    if ! STASH_ERR="$(git stash pop 2>&1)"; then
        echo "⚠️  Your stashed changes had a conflict with the new team code:" >&2
        printf '%s\n' "$STASH_ERR" >&2
        echo "   Resolve the conflict markers in those files, then run: git stash drop" >&2
    fi
fi

restore_env

# Show incoming commit summary
PULLED_COUNT="$(git rev-list --count "${OLD_HEAD}..${REMOTE_HEAD}" 2>/dev/null || echo 0)"
if [[ "$PULLED_COUNT" -gt 0 ]]; then
    echo ""
    echo "• Pulled ${PULLED_COUNT} new commit(s):"
    git log --oneline -n 10 "${OLD_HEAD}..${REMOTE_HEAD}" | sed 's/^/    /'
else
    echo "• Git is already up to date ($(git rev-parse --short HEAD))."
fi

# 6. Smart post-pull dependency, build & migration sync
CHANGED_FILES=""
if [[ "$OLD_HEAD" != "$NEW_HEAD" ]]; then
    CHANGED_FILES="$(git diff --name-only "$OLD_HEAD" "$NEW_HEAD" 2>/dev/null || true)"
fi

file_changed() {
    local pattern="$1"
    [[ "$FULL_SYNC" -eq 1 ]] && return 0
    [[ -n "$CHANGED_FILES" ]] && printf '%s\n' "$CHANGED_FILES" | grep -qE "$pattern"
}

if [[ "$NO_SYNC" -eq 0 ]]; then
    # 6a. Laravel KBI sync
    if [[ -d "$KBI_DIR" ]]; then
        cd "$KBI_DIR"

        if [[ ! -f ".env" && -f ".env.example" ]]; then
            echo "• Creating kbi/.env from .env.example..."
            cp .env.example .env
            if command -v php >/dev/null 2>&1; then
                php artisan key:generate --force --quiet || true
            fi
        fi

        if command -v composer >/dev/null 2>&1; then
            if [[ ! -d "vendor" ]] || file_changed '^kbi/composer\.(json|lock)$'; then
                echo "• Syncing Laravel PHP dependencies (composer install)..."
                composer install --no-interaction --prefer-dist --quiet
            fi
        fi

        if command -v npm >/dev/null 2>&1; then
            if [[ ! -d "node_modules" ]] || file_changed '^kbi/package(-lock)?\.json$'; then
                echo "• Syncing KBI frontend packages (npm install)..."
                if [[ -f "package-lock.json" ]]; then
                    npm ci --silent 2>/dev/null || npm install --silent
                else
                    npm install --silent
                fi
            fi

            if [[ ! -f "public/build/manifest.json" ]] || file_changed '^kbi/(package(-lock)?\.json|vite\.config\.|resources/(css|js)/)'; then
                echo "• Building KBI frontend assets (Vite)..."
                npm run build --silent
            fi
        fi

        if command -v php >/dev/null 2>&1 && [[ -d "vendor" ]]; then
            if [[ ! -L "public/storage" ]]; then
                php artisan storage:link --quiet 2>/dev/null || true
            fi

            if file_changed '^kbi/database/(migrations|seeders)/' || [[ "$PULLED_COUNT" -gt 0 ]]; then
                echo "• Running Laravel migrations & reference data..."
                php artisan migrate --force --quiet
                php artisan db:seed --class=ReferenceDataSeeder --force --quiet
            fi

            if [[ "$PULLED_COUNT" -gt 0 || "$FULL_SYNC" -eq 1 ]]; then
                echo "• Clearing Laravel caches..."
                php artisan optimize:clear --quiet
            fi
        fi

        cd "$ROOT_DIR"
    fi

    # 6b. Flutter mobile app sync
    if [[ -f "$ROOT_DIR/pubspec.yaml" ]] && command -v flutter >/dev/null 2>&1; then
        if [[ ! -d "$ROOT_DIR/.dart_tool" ]] || file_changed '^pubspec\.(yaml|lock)$'; then
            echo "• Syncing Flutter mobile dependencies (flutter pub get)..."
            flutter pub get >/dev/null
        fi
    fi

    # 6c. Optional Node mysql_api sync (only if teammate uses it)
    if [[ -d "$MYSQL_API_DIR/node_modules" ]] && command -v npm >/dev/null 2>&1; then
        if file_changed '^mysql_api/package(-lock)?\.json$'; then
            echo "• Syncing mysql_api Node packages..."
            (cd "$MYSQL_API_DIR" && npm install --silent)
        fi
    fi
fi

# Ensure scripts stay executable
chmod +x "$ROOT_DIR/pull.sh" "$ROOT_DIR/commit.sh" "$ROOT_DIR/host.sh" "$ROOT_DIR/start.sh" 2>/dev/null || true

echo ""
echo "════════════════════════════════════════════════════════"
echo "✅ Ready to continue working!"
echo "════════════════════════════════════════════════════════"
echo "  Branch:     ${TARGET_BRANCH} ($(git rev-parse --short HEAD))"
echo "  Env safety: kbi/.env preserved (not overwritten)"
echo "  Save work:  ./commit.sh \"feat: your update\""
echo "  Run stack:  ./host.sh"
echo "════════════════════════════════════════════════════════"

if [[ "$START_HOST" -eq 1 ]]; then
    echo ""
    exec "$ROOT_DIR/host.sh"
fi
