# ThaiyalSync Progress

Tagline: *Measure once, stitch always.*

## What's Done
- **Phase 1 (Design System, Login & Roles):** NestJS + Prisma + PostgreSQL, Firebase Auth + dev-only mock OTP (refuses production startup if enabled), OTP rate limits, multi-role `user_roles`, Admin CLI bootstrap, Admin Console, light-theme Flutter app (deep maroon `#6D1A2B`), English & Tamil, role-based nav & route guards.
- **Phase 2A (Customers, Templates & Measurements):** Encrypted customer & family profiles (`family_group_id`), blind-index phone search, system templates (Shirt, Pant, Blouse, Churidar) + custom templates (soft-deactivate fields), immutable dated measurement versions (`in` / `cm`, `templateSnapshot`, 6-month re-check reminders), cross-tailor isolation, and safe deletion preserving family members.
- **Phase 3A (Orders & Payment Records):** `orders`, `order_status_history`, and `payments` tables (money stored as whole paise), immutable `measurementSnapshot` on orders, status workflow (`received`, `cutting`, `stitching`, `ready`, `delivered`, `cancelled`), advance/partial/balance/refund tracking, real Tailor Home summary (`dueTodayCount`, `lateCount`, `pendingBalancePaise`, `New order`), Orders list + detail screens, Customer Detail `New order` button, cross-tailor isolation, and PII scrubbing on deletion.

## Verification (Latest)
- **Migrations (`20261227091527_phase3a_orders_payments`):** Applied to both `thaiyalsync` and `thaiyalsync_test`.
- **Backend Unit (`npm test`):** `7 passed, 7 total` suites, `25 passed, 25 total` tests.
- **Backend E2E (`npm run test:e2e`):** `3 passed, 3 total` suites (`phase1`, `phase2a`, `phase3a`), `9 passed, 9 total` tests (including 6-step Test Kumar balance/overpayment/full payment/snapshot/due-today/cancel flow).
- **Flutter (`flutter analyze --no-fatal-infos` & `flutter test`):** `0` errors; `14/14` tests passed.

## What's Pending
- **Phase 2B:** Dual-confirmation customer linking & Customer Portal ("My Measurements").
- **Phase 3B:** Cloth/design photos (Cloudflare R2 expiring links), QR bundle tags, ready-for-pickup notifications, offline drafts.
- **Phase 4–7:** Sharing work, Organisations (`ORG_TAILOR`), Machines & Service Providers, iOS/Next.js/voice/AI.

## Known Bugs / Notes
- On Windows, running `npx prisma generate` while `npm run start:dev` is active triggers `EPERM` on `query_engine-windows.dll.node`; stop the dev server before regenerating Prisma Client.
- Flutter `3.50.4` prints `deprecated_member_use` info notices for `package:flutter/material.dart` (non-fatal).

## How to Run
1. **Database:** `docker start thaiyalsync-db`
2. **Backend (`backend/`):** Configure `backend/.env` (see `.env.example`; never commit secrets) and run `npm run start:dev` (API on `http://localhost:3000/api/v1`).
3. **Flutter Web (`app/`):** `flutter run -d chrome --web-port=8080 --dart-define=ENABLE_MOCK_OTP_UI=true` (opens `http://localhost:8080`).
4. **Android Emulator (`app/`):** `flutter run -d android --dart-define=ENABLE_MOCK_OTP_UI=true` (auto-uses `http://10.0.2.2:3000/api/v1`).

## Next Step
- **Phase 2B** (Customer linking) or **Phase 3B** (Photos, QR tags & offline drafts) — awaiting your approval.
