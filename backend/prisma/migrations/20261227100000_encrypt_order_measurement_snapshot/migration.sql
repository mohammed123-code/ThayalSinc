-- AlterTable
ALTER TABLE "orders"
  DROP COLUMN IF EXISTS "measurement_snapshot",
  ADD COLUMN "measurement_snapshot_encrypted" TEXT;
