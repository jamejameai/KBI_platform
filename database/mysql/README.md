# KBI Digital Menu — Docker + MySQL Backend

Self-hosted MySQL 8.0 + Node API backend for KBI Digital Menu online & QR
ordering, running alongside the existing `angkor-mysql` container (`kbi_menu`
database).

## Start / Stop

1. Create the `kbi_menu` database and tables inside `angkor-mysql` (and optional
   `demo-cafe-01` seed data):

   ```bash
   docker exec -i angkor-mysql mysql --default-character-set=utf8mb4 -u root -pangkor_root_pass < database/mysql/01_kbi_menu.sql
   docker exec -i angkor-mysql mysql --default-character-set=utf8mb4 -u root -pangkor_root_pass -e "GRANT ALL PRIVILEGES ON kbi_menu.* TO 'angkor'@'%'; FLUSH PRIVILEGES;"
   docker exec -i angkor-mysql mysql --default-character-set=utf8mb4 -u angkor -pangkor_dev_pass kbi_menu < database/mysql/02_demo_shop.sql
   ```

2. Build and start the development containers (starts `kbi-api` on port `4000`
   and `kbi-ai` Python AI Studio on port `8765` automatically):

   ```bash
   # Option A: Start API + Python AI Studio alongside existing MySQL
   docker compose -f docker-compose.mysql.yml up -d --build

   # Option B: Start full development stack (MySQL + phpMyAdmin + API + AI)
   docker compose up -d --build
   # or simply:
   ./start.sh
   ```

3. Verify health & demo customer web menu:

   ```bash
   curl http://127.0.0.1:4000/health
   curl http://127.0.0.1:8765/health
   # Open in browser (or on phone over same Wi-Fi using Mac LAN IP):
   # http://<MAC_LAN_IP>:4000/m/demo-cafe-01?t=DemoTable1DemoTable1_1
   ```

4. Inspect database tables in phpMyAdmin (`angkor-pma`): `http://127.0.0.1:8082`
   (database `kbi_menu`).

## Run / Install the App Against Docker + MySQL

```bash
flutter build ios --release \
  --dart-define=KBI_API_URL=http://<MAC_LAN_IP>:4000 \
  --dart-define=KBI_MENU_WEB_URL=http://<MAC_LAN_IP>:4000

xcrun devicectl device install app --device <UDID> build/ios/iphoneos/Runner.app
```

When signing in inside **More → Menu & orders → Settings → Online ordering**,
read the 6-digit OTP code from the API container logs:

```bash
docker logs -f kbi-api
# Look for: [KBI OTP] owner@example.com -> 123456
```

## Tests

```bash
cd mysql_api && npm test
KBI_API_URL=http://127.0.0.1:4000 flutter test test/menu/http_menu_remote_test.dart
```
