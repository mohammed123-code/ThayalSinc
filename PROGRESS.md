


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

## Phase 2A — Customers, Templates & Versioned Measurements (COMPLETED)

### Completed Items
- **UI & Design Refinements (applied across Phase 1 & 2A):**
  - Tagline (`Measure once, stitch always.` / `ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.`) now appears **only once per screen** (`showTagline: false` on sidebar wordmark, removed from short banners).
  - Role-based navigation & route guarding (`Customer`: Home, Orders, Profile; `Home Tailor` / `Org Owner` / dual-role: Home, Customers, Orders, Machines, Profile), custom `SewingMachineIcon`, `58px` `SewingMachineBanner`, Tamil role badges & tagline, and `"Coming soon"` copy.
  - `SectionCard` uses `Material(color: AppColors.surface, shape: ...)` so `ListTile`/`SwitchListTile` ink splashes & backgrounds always render cleanly.
- **Database (`20261227083514_phase2a_customers_measurements`):**
  - Added `customers`, `measurement_templates`, `measurement_template_fields`, and `measurements` (`UNIQUE (customer_id, template_id, version_number)` + `template_snapshot`).
  - Applied to both `thaiyalsync` and `thaiyalsync_test`.
- **Backend (`backend/`):**
  - `CustomersModule`: create, list, search by name or exact phone (via HMAC blind index), edit, archive, and family profiles sharing one phone number (`family_group_id`). Strictly scoped to `ownerTailorId === currentUser.id`; phone numbers and notes encrypted with AES-256-GCM; access/changes audit-logged.
  - `TemplatesModule`: auto-seeds Shirt (`சட்டை`), Pant (`பேண்ட்`), Blouse (`ரவிக்கை`), and Churidar (`சுடிதார்`) system templates; supports custom templates & fields; soft-deactivates removed fields (`isActive: false`) so old measurements never break.
  - `MeasurementsModule`: immutable dated versions (`v1`, `v2`, ...), `in` ↔ `cm` conversion, `templateSnapshot`, encrypted `valuesEncrypted` & `notesEncrypted`, 6-month default re-check reminders (`recheckDueAt`, `/measurements/recheck-due`), and audit logging.
  - `AdminService.resolveDeletionRequest`: completing a deletion request erases/anonymises that person's linked customer records, measurements, and notes (plus explicitly admin-verified `unlinkedCustomerIds` when `unlinkedOwnershipVerified: true`) **without erasing other family members sharing the phone number**.
- **Flutter App (`app/`):**
  - `CustomersScreen`, `CustomerFormScreen`, `CustomerDetailScreen`, `MeasurementEntryScreen`, `MeasurementHistoryScreen`, `TemplatesScreen` (English & Tamil, reusing `SectionCard`, `StatusBadge`, `StitchDivider`, `LoadingStateView`, `EmptyStateView`, `ErrorStateView`).

### Phase 2A Verification Results
- `npx prisma migrate dev --name phase2a_customers_measurements` (`thaiyalsync`): **Passed**.
- `npx prisma migrate deploy` (`thaiyalsync_test`): **Passed**.
- `npm run build` (NestJS): **Passed** (0 errors).
- `npm test` (Jest unit): **Passed** — `6 passed, 6 total` suites, `23 passed, 23 total` tests.
- `npm run test:e2e` (against `thaiyalsync_test`, 0 skipped): **Passed** — `2 passed, 2 total` suites (`phase1.e2e-spec.ts`, `phase2a.e2e-spec.ts`), `6 passed, 6 total` tests.
- `flutter analyze --no-fatal-infos`: **Passed** (`0` errors; `22` Flutter 3.50 `deprecated_member_use` info notices for `package:flutter/material.dart`).
- `flutter test`: **Passed** — `All tests passed!` (`12/12` tests in `test/phase1_test.dart`).

---

## Phase 2B — Customer Linking (NOT STARTED — awaiting approval)
- `customer_link_requests` table and endpoints.
- Dual-confirmation linking (active only when BOTH logged-in customer and owning tailor confirm).
- Minimal tailor-name-only preview before confirmation (no customer names or details).
- Multi-tailor, family member, and recycled phone number tests.
- Customer Portal "My Measurements" screen.

## Phases 3–7 — Planned
- Phase 3: Orders, photos (R2), status, payments, offline drafts
- Phase 4: Sharing work
- Phase 5: Organisations (`ORG_TAILOR` invitations)
- Phase 6: Machines and services
- Phase 7: iOS, public website (Next.js), full offline sync, Tamil voice entry, AI delivery date prediction
