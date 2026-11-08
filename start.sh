#!/usr/bin/env bash

# ============================================================================
# CAMBODIA SUPER APP — ONE COMMAND RUNNER & SERVER HOST
# Hosts all 4 applications + Developer Hub Mission Control
# ============================================================================

set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🇰🇭 Starting Cambodia Super App All-in-One Server..."

# Ensure permissions
chmod +x scripts/dev-orchestrator.js

# Launch the orchestrator in Node
# Open browser after 2 seconds
(sleep 2 && open "http://localhost:3000" 2>/dev/null || true) &

exec node scripts/dev-orchestrator.js

