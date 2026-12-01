#!/usr/bin/env bash
# ==============================================================================
# KBI — One-Command Team Commit & Push (Connected with ./pull.sh)
# Fast, safe, professional Git workflow for the whole team:
#   • Automatically excludes secrets (kbi/.env, .env.local, keys) & scans diffs
#   • Runs fast syntax checks on staged .php, .sh, and .json files
#   • Syncs with teammates via ./pull.sh before pushing (zero push-rejection loops)
#   • Supports Conventional Commits (--type feat|fix|ui|chore|refactor|docs|test)
#   • Optional --check flag to run Laravel Pint + PHPUnit + Flutter analyze first
#
# Usage:
#   ./commit.sh "feat: add order sound alerts"      # Stage, sync, commit & push
#   ./commit.sh                                     # Guided interactive commit
#   ./commit.sh --type fix "fix mini app launch"    # Adds "fix: " prefix cleanly
#   ./commit.sh --check "feat: update digital menu" # Run Pint/tests/analyze first
#   ./commit.sh --no-push "wip: checkpoint"         # Commit locally without pushing
#   ./commit.sh --branch feat/pos "add pos tweak"   # Switch/create branch & push
#   ./commit.sh --dry-run                           # Preview staged files safely
#   ./commit.sh -h | --help                         # Show this help message
# ==============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
KBI_DIR="$ROOT_DIR/kbi"
PULL_SCRIPT="$ROOT_DIR/pull.sh"

REMOTE="${KBI_GIT_REMOTE:-origin}"
COMMIT_TYPE=""
COMMIT_MSG=""
TARGET_BRANCH=""
NO_PUSH=0
NO_PULL=0
RUN_CHECKS=0
DRY_RUN=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        -m|--message)
            COMMIT_MSG="${2:?Missing message for $1}"
            shift 2
            ;;
        -t|--type)
            COMMIT_TYPE="${2:?Missing type for $1}"
            shift 2
            ;;
        -b|--branch)
            TARGET_BRANCH="${2:?Missing branch name for $1}"
            shift 2
            ;;
        -r|--remote)
            REMOTE="${2:?Missing remote name for $1}"
            shift 2
            ;;
        --no-push)
            NO_PUSH=1
            shift
            ;;
        --no-pull)
            NO_PULL=1
            shift
            ;;
        --check)
            RUN_CHECKS=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        -h|--help)
            sed -n '2,20p' "$0"
            exit 0
            ;;
        -*)
            echo "❌ Unknown option: $1 (use ./commit.sh --help)" >&2
            exit 1
            ;;
        *)
            if [[ -z "$COMMIT_MSG" ]]; then
                COMMIT_MSG="$1"
            else
                COMMIT_MSG="${COMMIT_MSG} $1"
            fi
            shift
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

# Switch or create target branch if requested (skip in dry-run)
if [[ -n "$TARGET_BRANCH" && "$TARGET_BRANCH" != "$CURRENT_BRANCH" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "• [dry-run] Would switch branch: ${CURRENT_BRANCH} → ${TARGET_BRANCH}"
    else
        echo "• Switching branch: ${CURRENT_BRANCH} → ${TARGET_BRANCH}..."
        if git show-ref --verify --quiet "refs/heads/${TARGET_BRANCH}"; then
            git checkout "$TARGET_BRANCH"
        else
            git checkout -b "$TARGET_BRANCH"
        fi
        CURRENT_BRANCH="$TARGET_BRANCH"
    fi
fi

echo "🇰🇭 KBI Team Commit — ${REMOTE}/${CURRENT_BRANCH}"
echo "────────────────────────────────────────────────────────"

# Helper: never allow secret/local env files to be staged
PROTECTED_PATHS=(
    ".env"
    ".env.local"
    "kbi/.env"
    "kbi/.env.local"
    "kbi/.env.production"
    "mysql_api/.env"
    "ai_studio/.env"
)

unstage_protected() {
    for p in "${PROTECTED_PATHS[@]}"; do
        git reset -q HEAD -- "$p" 2>/dev/null || true
    done
    # Also unstage any *.pem, *.key, *.p12, or *.env.local files anywhere
    local extra
    extra="$(git diff --cached --name-only | grep -E '(^|/)\.env(\.[^/]+)?$|\.(pem|key|p12|jks|keystore)$|google-services\.json$|GoogleService-Info\.plist$' | grep -vE '\.env\.example$' || true)"
    if [[ -n "$extra" ]]; then
        while IFS= read -r f; do
            [[ -n "$f" ]] && git reset -q HEAD -- "$f" 2>/dev/null || true
        done <<< "$extra"
    fi
}

# Check if there are any non-protected changes to commit
stage_preview_or_all() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        local raw
        raw="$(git status --porcelain)"
        if [[ -z "$raw" ]]; then
            echo "• Nothing to commit — working tree is clean."
            return 1
        fi
        local filtered=""
        while IFS= read -r line; do
            local path="${line#???}"
            # Strip quotes if git quoted a path
            path="${path#\"}"
            path="${path%\"}"
            if [[ "$path" == "kbi/.env" || "$path" == ".env" || "$path" == ".env.local" || "$path" == *"/.env.local" ]]; then
                echo "  🔒 Protected (skipped): ${path}"
                continue
            fi
            filtered="${filtered}${line}"$'\n'
        done <<< "$raw"

        if [[ -z "$filtered" ]]; then
            echo "• Only protected .env files changed — nothing to commit."
            return 1
        fi
        echo "• [dry-run] Files that would be committed:"
        printf '%s' "$filtered" | sed 's/^/    /'
        return 0
    fi

    # Ensure scripts remain executable before staging
    chmod +x "$ROOT_DIR/pull.sh" "$ROOT_DIR/commit.sh" "$ROOT_DIR/host.sh" "$ROOT_DIR/start.sh" 2>/dev/null || true

    git add -A
    unstage_protected

    if git diff --cached --quiet; then
        echo "• Nothing to commit (protected .env files are always excluded)."
        return 1
    fi
    return 0
}

if ! stage_preview_or_all; then
    exit 0
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo ""
    echo "✅ Dry run complete — no files were staged, committed, or pushed."
    exit 0
fi

STAGED_FILES="$(git diff --cached --name-only)"
STAGED_COUNT="$(printf '%s\n' "$STAGED_FILES" | grep -c . || echo 0)"

echo "• Staged ${STAGED_COUNT} file(s) (kbi/.env & secrets automatically excluded):"
printf '%s\n' "$STAGED_FILES" | head -n 15 | sed 's/^/    /'
if [[ "$STAGED_COUNT" -gt 15 ]]; then
    echo "    ... and $((STAGED_COUNT - 15)) more file(s)"
fi

# 1. Secret leak scan on staged additions (Telegram bot tokens, private keys)
echo "• Scanning staged diff for accidental secrets..."
ADDED_LINES="$(git diff --cached -U0 | grep -E '^\+' | grep -vE '^\+\+\+' || true)"
if printf '%s\n' "$ADDED_LINES" | grep -qE 'BEGIN (RSA |EC |DSA |OPENSSH )?PRIVATE KEY'; then
    echo "❌ Blocked: staged diff contains a private key! Remove it before committing." >&2
    git reset -q HEAD
    exit 1
fi
# Catch real Telegram tokens (ignore obvious fake/test tokens inside tests/)
NON_TEST_ADDED="$(git diff --cached -U0 -- ':!kbi/tests/*' ':!test/*' | grep -E '^\+' | grep -vE '^\+\+\+' || true)"
if printf '%s\n' "$NON_TEST_ADDED" | grep -qE '[0-9]{8,12}:AA[A-Za-z0-9_-]{30,}'; then
    echo "❌ Blocked: staged diff appears to contain a live Telegram bot token! Keep tokens in kbi/.env only." >&2
    git reset -q HEAD
    exit 1
fi

# 2. Fast syntax checks on staged .sh, .php, and .json files
echo "• Running fast syntax checks..."
while IFS= read -r f; do
    [[ -z "$f" || ! -f "$ROOT_DIR/$f" ]] && continue
    case "$f" in
        *.sh)
            if ! bash -n "$ROOT_DIR/$f"; then
                echo "❌ Shell syntax error in $f" >&2
                exit 1
            fi
            ;;
        *.php)
            if command -v php >/dev/null 2>&1; then
                if ! php -l "$ROOT_DIR/$f" >/dev/null 2>&1; then
                    echo "❌ PHP syntax error in $f:" >&2
                    php -l "$ROOT_DIR/$f" >&2 || true
                    exit 1
                fi
            fi
            ;;
        *.json)
            if command -v php >/dev/null 2>&1; then
                if ! php -r 'json_decode(file_get_contents($argv[1]), true, 512, JSON_THROW_ON_ERROR);' "$ROOT_DIR/$f" 2>/dev/null; then
                    echo "❌ Invalid JSON in $f" >&2
                    exit 1
                fi
            fi
            ;;
    esac
done <<< "$STAGED_FILES"

# 3. Optional full quality checks (--check: Pint + PHPUnit + Flutter analyze)
if [[ "$RUN_CHECKS" -eq 1 ]]; then
    if printf '%s\n' "$STAGED_FILES" | grep -q '^kbi/.*\.php$'; then
        if [[ -x "$KBI_DIR/vendor/bin/pint" ]]; then
            echo "• Formatting Laravel PHP files (Pint)..."
            (cd "$KBI_DIR" && vendor/bin/pint --dirty --quiet)
            git add -A
            unstage_protected
        fi
        if command -v php >/dev/null 2>&1 && [[ -f "$KBI_DIR/artisan" ]]; then
            echo "• Running Laravel test suite..."
            (cd "$KBI_DIR" && php artisan test --compact)
        fi
    fi
    if printf '%s\n' "$STAGED_FILES" | grep -qE '^(lib|test)/.*\.dart$'; then
        if command -v flutter >/dev/null 2>&1; then
            echo "• Running Flutter analyzer..."
            flutter analyze --no-fatal-infos
        fi
    fi
fi

# 4. Build or prompt for a clean professional commit message
if [[ -z "$COMMIT_MSG" ]]; then
    if [[ ! -t 0 ]]; then
        echo "❌ No commit message provided. Pass one like: ./commit.sh \"feat: your update\"" >&2
        exit 1
    fi
    echo ""
    echo "Choose commit type:"
    echo "  1) feat      (new feature)"
    echo "  2) fix       (bug fix)"
    echo "  3) ui        (UI / UX improvement)"
    echo "  4) refactor  (code cleanup)"
    echo "  5) chore     (config / scripts / deps)"
    echo "  6) custom    (write your own message)"
    printf "Type [1-6, default 1]: "
    read -r choice
    case "${choice:-1}" in
        1) COMMIT_TYPE="feat" ;;
        2) COMMIT_TYPE="fix" ;;
        3) COMMIT_TYPE="ui" ;;
        4) COMMIT_TYPE="refactor" ;;
        5) COMMIT_TYPE="chore" ;;
        *) COMMIT_TYPE="" ;;
    esac

    printf "Commit message: "
    read -r COMMIT_MSG
    COMMIT_MSG="$(printf '%s' "$COMMIT_MSG" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    if [[ -z "$COMMIT_MSG" ]]; then
        echo "❌ Commit cancelled — message cannot be empty." >&2
        git reset -q HEAD
        exit 1
    fi
fi

if [[ -n "$COMMIT_TYPE" ]]; then
    if ! printf '%s' "$COMMIT_MSG" | grep -qE '^[a-z]+(\([^)]+\))?: '; then
        COMMIT_MSG="${COMMIT_TYPE}: ${COMMIT_MSG}"
    fi
fi

# 5. Create the commit
echo "• Creating commit: ${COMMIT_MSG}"
git commit -m "$COMMIT_MSG"

COMMIT_HASH="$(git rev-parse --short HEAD)"

# 6. Sync with teammates via ./pull.sh & push cleanly
if [[ "$NO_PUSH" -eq 0 ]]; then
    if [[ "$NO_PULL" -eq 0 ]]; then
        echo "• Checking ${REMOTE}/${CURRENT_BRANCH} for teammate updates..."
        git fetch "$REMOTE" --prune >/dev/null 2>&1 || true

        if git show-ref --verify --quiet "refs/remotes/${REMOTE}/${CURRENT_BRANCH}"; then
            BEHIND_COUNT="$(git rev-list --count "HEAD..${REMOTE}/${CURRENT_BRANCH}" 2>/dev/null || echo 0)"
            if [[ "$BEHIND_COUNT" -gt 0 ]]; then
                echo "• Remote has ${BEHIND_COUNT} new teammate commit(s) — running ./pull.sh --no-sync first..."
                if [[ -x "$PULL_SCRIPT" ]]; then
                    "$PULL_SCRIPT" --no-sync --branch "$CURRENT_BRANCH" --remote "$REMOTE"
                else
                    git pull --rebase "$REMOTE" "$CURRENT_BRANCH"
                fi
                COMMIT_HASH="$(git rev-parse --short HEAD)"
            fi
        fi
    fi

    echo "• Pushing ${CURRENT_BRANCH} to ${REMOTE}..."
    if ! git push -u "$REMOTE" "$CURRENT_BRANCH"; then
        if [[ "$NO_PULL" -eq 0 && -x "$PULL_SCRIPT" ]]; then
            echo "• Push needs latest remote commits — syncing with ./pull.sh --no-sync and retrying..."
            "$PULL_SCRIPT" --no-sync --branch "$CURRENT_BRANCH" --remote "$REMOTE"
            COMMIT_HASH="$(git rev-parse --short HEAD)"
            git push -u "$REMOTE" "$CURRENT_BRANCH"
        else
            echo "❌ Push failed. Run ./pull.sh then retry: git push -u ${REMOTE} ${CURRENT_BRANCH}" >&2
            exit 1
        fi
    fi
fi

echo ""
echo "════════════════════════════════════════════════════════"
if [[ "$NO_PUSH" -eq 1 ]]; then
    echo "✅ Committed locally (not pushed)"
else
    echo "✅ Committed & Pushed to ${REMOTE}/${CURRENT_BRANCH}"
fi
echo "════════════════════════════════════════════════════════"
echo "  Commit:     ${COMMIT_HASH} — ${COMMIT_MSG}"
echo "  Branch:     ${CURRENT_BRANCH}"
echo "  Env safety: kbi/.env & secrets excluded"
if [[ "$NO_PUSH" -eq 0 ]]; then
    echo "  Team sync:  Teammates can run ./pull.sh to get this update"
fi
echo "════════════════════════════════════════════════════════"
