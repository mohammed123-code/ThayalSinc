# ThaiyalSync Progress

Tagline: *Measure once, stitch always.*

## What's Done
- **Phase 1 (Design System, Login & Roles):** NestJS + Prisma + PostgreSQL, Firebase Auth + dev-only mock OTP (refuses production startup if enabled), OTP rate limits, multi-role `user_roles`, Admin CLI bootstrap, Admin Console, light-theme Flutter app (deep maroon `#6D1A2B`), English & Tamil, role-based nav & route guards.
- **Phase 2A (Customers, Templates & Measurements):** Encrypted customer & family profiles, blind-index phone search, system + custom templates, immutable dated measurement versions (`in` / `cm`, `templateSnapshot`, 6-month re-check reminders), cross-tailor isolation, and safe deletion preserving family members.
- **Phase 3A & 3B (Orders, Payments, Photos, QR, Mock SMS, Offline Drafts):**
  - `orders`, `order_status_history`, `payments` (whole paise), `order_photos`, `notification_logs`.
  - Encrypted `notesEncrypted` AND `measurementSnapshotEncrypted` (fixed in `20261227100000_encrypt_order_measurement_snapshot`).
  - `Asia/Kolkata` (IST) day boundaries, invalid refunds blocked, private photo storage (`PhotoStorageService` + `LocalDiskPhotoStorage`), opaque `qrToken`, mock `"Ready for pickup"` SMS, offline drafts (`OrderDraftStorage` + `clientDraftId`).

## Audit Findings & Verification (Latest)
- **Flutter Tests (`flutter test`):** `17/17` passed (including Phase 3B `OrderDraftStorage`, `OrderFormScreen`, `OrderDetailScreen` tests).
- **Flutter Analyze (`flutter analyze --no-fatal-infos`):** `0` errors (`27` info notices).
- **DB Migrations (`20261227100000_encrypt_order_measurement_snapshot`):** Applied to `thaiyalsync` and `thaiyalsync_test`.
- **Backend `prisma generate` / `npm test`:** Blocked on Windows `EPERM` (`query_engine-windows.dll.node` locked by running `npm run start:dev` process); stop `npm run start:dev` and re-run `npx prisma generate && npm test && npm run test:e2e`.
- **GitHub Actions:** `Backend CI` passes (unit tests only, no E2E job); `Flutter App CI` fails at `flutter analyze` due to Flutter `3.50.4` `deprecated_member_use` info notices on `package:flutter/material.dart`.
- **Android Emulator:** `Medium_Phone_API_37.0` exists, but `app/android/` and `app/web/` runner directories have not been generated yet (`flutter build apk --debug` fails with missing `app/android/app/build.gradle`).

## What's Pending (Awaiting Approval)
- Generate `app/android/` & `app/web/` (`flutter create --platforms=android,web .`) and test on `Medium_Phone_API_37.0`.
- Fix `Flutter App CI` (`--no-fatal-infos` or `material_ui` migration) & add `test:e2e` to `Backend CI`.
- Wire `firebase_core` + `firebase_auth` in Flutter for real OTP (currently mock-only in UI).
- Camera QR scanning & QR printing.
- **Phase 2B** (Customer linking), **Phase 4–7** (Sharing, Organisations, Machines & Services, R2, iOS, Next.js).

## How to Run
1. **Database:** `docker start thaiyalsync-db`
2. **Backend (`backend/`):** Stop any running `start:dev`, run `npx prisma generate`, then `npm run start:dev`.
3. **Flutter Web (`app/`):** `flutter run -d chrome --web-port=8080 --dart-define=ENABLE_MOCK_OTP_UI=true`.
