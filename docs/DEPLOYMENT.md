# Production Deployment Guide — Cambodia Super App

## 1. Backend & Database Deployment (Supabase Cloud)
1. Create a new Supabase project in the Singapore (`ap-southeast-1`) region for minimum latency to Cambodia.
2. Link your local CLI to the Supabase project:
   ```bash
   supabase login
   supabase link --project-ref <your-project-ref>
   ```
3. Push database migrations and seed data:
   ```bash
   supabase db push
   ```
4. Verify RLS policies are enabled across all 22 public tables in the Supabase Dashboard.

---

## 2. Web Portals Deployment (Cloudflare Pages / Vercel - Free Tier)
Deploy both the **Merchant Portal** and **Admin Portal** as static single-page applications:

### Merchant Portal (`apps/merchant_portal`):
- **Framework Preset:** Vite
- **Root Directory:** `apps/merchant_portal`
- **Build Command:** `pnpm build`
- **Output Directory:** `dist`
- **Environment Variables:**
  - `VITE_SUPABASE_URL`: Your Supabase production URL
  - `VITE_SUPABASE_ANON_KEY`: Your Supabase public anon key

### Super Admin Portal (`apps/admin_portal`):
- **Framework Preset:** Vite
- **Root Directory:** `apps/admin_portal`
- **Build Command:** `pnpm build`
- **Output Directory:** `dist`

---

## 3. Flutter Mobile Applications Deployment

### Android (Google Play Console):
1. Configure keystore in `android/app/build.gradle`.
2. Build optimized release App Bundle:
   ```bash
   cd apps/customer_app
   flutter build appbundle --release
   ```
3. Repeat for `apps/driver_app`.

### iOS (Apple App Store / TestFlight):
1. Configure Apple Developer Team and Provisioning Profiles in Xcode.
2. Build iOS release IPA:
   ```bash
   cd apps/customer_app
   flutter build ipa --release
   ```

