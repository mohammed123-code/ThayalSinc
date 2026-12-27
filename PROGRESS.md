


# ThaiyalSync Progress

Tagline: *Measure once, stitch always.*

## Confirmed Preferences & Cross-Phase Security Rules
- **Theme:** Light theme only, deep maroon accent (`#6D1A2B`), warm off-white background (`#F9F7F5`), dark grey text (`#2B2B2B`).
- **Default measurement re-check reminder:** `6` months (editable per customer).
- **Mock OTP:** `ENABLE_MOCK_OTP=false` by default. Backend refuses to start if enabled when `NODE_ENV=production`.
- **Roles:** Multi-role via `user_roles`. At signup allow only `CUSTOMER`, `HOME_TAILOR`, `ORG_OWNER`, or pending `SERVICE_PROVIDER` (needs admin approval). `ORG_TAILOR` is invitation-only. `ADMIN` is bootstrapped via CLI only.
- **Phase 2 Customer Linking Rule (Approved):**
  - A customer link becomes active (`customers.linked_user_id` set) **only when BOTH** the logged-in customer and the owning tailor have confirmed it.
  - Before both confirm, the customer sees **only the tailor's name** — no customer names, relationships, measurements, or details.
  - Tests required for dual confirmation, minimal preview, multi-tailor, family members, and recycled phone numbers.
- **Phase 2 Deletion Rule (Approved):**
  - Completing a deletion request must also delete or anonymise that person's linked customer records, measurements, notes, and link requests.
  - Must **not** erase other family members who share the phone number.
  - For unlinked records, an admin must explicitly verify ownership (`unlinkedOwnershipVerified: true`) before completing.
  - Tests required proving family members are preserved and unlinked records require admin ownership verification.

---

## Phase 1 — Design System, Login & Roles (COMPLETED)

### Completed Items
- **Root & CI:**
  - `.env.example` (no real secrets, `ENABLE_MOCK_OTP=false`)
  - `.gitignore`
  - `.github/workflows/backend-ci.yml`
  - `.github/workflows/app-ci.yml`
- **Backend (`backend/` — NestJS + TypeScript + Prisma + PostgreSQL):**
  - Prisma schema (`users`, `user_roles`, `otp_challenges`, `audit_logs`, `data_deletion_requests`) + Prisma Client v6.19.3 generated.
  - `env.validation.ts`: hard startup block when `ENABLE_MOCK_OTP=true` and `NODE_ENV=production`.
  - `CryptoService`: AES-256-GCM encryption (`v1:iv:tag:ct`) + HMAC-SHA256 blind index for exact phone lookup.
  - `AuthModule`: Firebase Auth verification + dev-only mock OTP (only mounted when `ENABLE_MOCK_OTP=true` and non-production) with per-phone cooldown & hourly rate limits + `@nestjs/throttler`.
  - `UsersModule`: profile view/update, multi-role signup (`CUSTOMER`, `HOME_TAILOR`, `ORG_OWNER`, pending `SERVICE_PROVIDER`; rejects `ORG_TAILOR` and `ADMIN`), data deletion request (with `includesUnlinkedRecords` flag).
  - `AdminModule` (`ADMIN`-only): approve/reject pending `SERVICE_PROVIDER` requests, resolve deletion requests (requires `resolutionNotes`, blocks `COMPLETED` on unlinked records unless `unlinkedOwnershipVerified: true`, transactionally anonymises user PII and revokes roles), view audit logs.
  - `AuditModule`: audit logging for role grants/approvals/rejections, profile updates, deletion requests/resolutions, and admin bootstrap.
  - `src/scripts/bootstrap-admin.ts`: secure CLI-only first admin bootstrap (refuses if an active `ADMIN` already exists).
  - `HealthModule`: `GET /api/v1/health`.
  - `test/phase1.e2e-spec.ts` + `test/jest-e2e.json`: Phase 1 E2E suite for login, OTP rate limits, encrypted phone storage, multi-role permissions, admin approvals, and deletion request workflow against a separate `TEST_DATABASE_URL` (refuses to run if DB name does not contain `test`).
  - `main.ts`: CORS configured for local Flutter web dev server (`http://localhost:<port>` / `http://127.0.0.1:<port>`) in non-production, strict `CORS_ORIGINS` allow-list in production.
- **Flutter App (`app/` — Android & Web, iOS-compatible):**
  - `app_config.dart`: auto-resolves `http://10.0.2.2:3000/api/v1` on Android emulator and `http://localhost:3000/api/v1` on web / desktop / iOS simulator (overridable via `--dart-define=API_BASE_URL=...`).
  - Light theme design system (`AppTheme`, `AppColors` deep maroon).
  - English & Tamil ARB files (`app_en.arb`, `app_ta.arb`).
  - Responsive navigation shell (bottom tabs on mobile, sidebar on web).
  - Reusable loading, empty, and error state views.
  - Phase 1 screens: Login, OTP Verification, Multi-Role Selection (hides `ORG_TAILOR` and `ADMIN`, marks `SERVICE_PROVIDER` as needs approval), Home shell, Profile & Settings (with language/unit toggles + deletion request dialog), Admin Console.
  - Widget tests written in `app/test/phase1_test.dart`.

### Verification Results
- `npx prisma generate`: **Passed** (Prisma Client v6.19.3).
- `npm run build`: **Passed** (0 errors).
- `npm test` (Jest): **Passed** — `5 passed, 5 total` test suites, `20 passed, 20 total` tests:
  - `src/config/env.validation.spec.ts`
  - `src/common/crypto/crypto.service.spec.ts`
  - `src/auth/auth.service.spec.ts`
  - `src/admin/admin.service.spec.ts`
  - `src/users/users.service.spec.ts`
- `flutter analyze --no-fatal-infos`: **Passed** (`0` errors; `15` Flutter 3.50 `deprecated_member_use` info notices for `package:flutter/material.dart`).
- `flutter test`: **Passed** — `All tests passed!` (4/4 tests in `test/phase1_test.dart`):
  - `AppTheme uses light mode and deep maroon accent`
  - `AppConfig uses 10.0.2.2 on Android emulator and localhost otherwise`
  - `RoleSelectionScreen allows signup roles and hides ORG_TAILOR/ADMIN`
  - `ResponsiveShell renders bottom nav on mobile width`
- PostgreSQL migrations (`20261227073502_phase1_init` on Docker `thaiyalsync-db`, `postgres:18`, port `5433`):
  - `thaiyalsync` (`prisma migrate dev --name phase1_init`): **Passed**.
  - `thaiyalsync_test` (`prisma migrate deploy`): **Passed**.
- `npm run test:e2e` (against `thaiyalsync_test`, 0 skipped): **Passed** — `1 passed, 1 total` test suite, `3 passed, 3 total` tests:
  - `GET /api/v1/health reports database ok` (90 ms)
  - `denies unauthenticated requests to protected routes` (30 ms)
  - `completes login, enforces OTP cooldown, multi-role rules, admin approval, and deletion` (2776 ms)

---

## Phase 2 — Customers & Measurements (NOT STARTED — awaiting approval)
- Tables: `customers`, `customer_link_requests`, `measurement_templates`, `measurement_template_fields`, `measurements` (`UNIQUE (customer_id, template_id, version_number)` + `template_snapshot`).
- Enforce dual-confirmation customer linking & minimal tailor-name-only preview.
- Enforce thorough deletion of linked records/measurements/notes/link requests without erasing other family members sharing the phone number.
- Add Jest e2e isolation tests (cross-tailor denial, unlinked/single-confirmed denial, family preservation on deletion).
- Build Phase 2 Flutter screens.

## Phases 3–7 — Planned
- Phase 3: Orders, photos (R2), status, payments, offline drafts
- Phase 4: Sharing work
- Phase 5: Organisations (`ORG_TAILOR` invitations)
- Phase 6: Machines and services
- Phase 7: iOS, public website (Next.js), full offline sync, Tamil voice entry, AI delivery date prediction
