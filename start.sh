#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

echo "🇰🇭 Kampuchea Business Intelligence (KBI) — Starting Development Stack"
echo "Services: MySQL (3308), phpMyAdmin (8082), KBI API & Web Menu (4000), Python AI Studio (8765)"

docker compose up -d --build

echo ""
echo "✅ All services running:"
echo "   - Python AI Studio:   http://localhost:8765 (Health: http://localhost:8765/health)"
echo "   - KBI API & Web Menu: http://localhost:4000 (Health: http://localhost:4000/health)"
echo "   - phpMyAdmin:         http://localhost:8082 (User: angkor, Pass: angkor_dev_pass)"
echo "   - MySQL Database:     localhost:3308 (DB: kbi_menu, User: angkor)"
echo ""
echo "Run mobile app against local Docker:"
echo "   flutter run --dart-define=KBI_API_URL=http://localhost:4000"
