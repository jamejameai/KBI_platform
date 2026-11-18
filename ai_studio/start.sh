#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PYTHON_BIN="$ROOT_DIR/ai_studio/.venv/bin/python"

if [[ ! -x "$PYTHON_BIN" ]]; then
  echo "Missing virtualenv at $PYTHON_BIN"
  exit 1
fi

HOST="${KBI_STUDIO_HOST:-127.0.0.1}"
PORT="${KBI_STUDIO_PORT:-8765}"

cd "$ROOT_DIR"
exec "$PYTHON_BIN" -m uvicorn ai_studio.server:app --host "$HOST" --port "$PORT"
