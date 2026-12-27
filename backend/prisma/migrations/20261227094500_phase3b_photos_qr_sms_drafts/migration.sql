-- CreateEnum
CREATE TYPE "PhotoKind" AS ENUM ('CLOTH', 'DESIGN');

-- AlterTable
ALTER TABLE "orders"
  ADD COLUMN "qr_token" VARCHAR(64) NOT NULL DEFAULT gen_random_uuid()::text,
  ADD COLUMN "client_draft_id" VARCHAR(64);

-- CreateTable
CREATE TABLE "order_photos" (
    "id" UUID NOT NULL,
    "order_id" UUID NOT NULL,
    "owner_tailor_id" UUID NOT NULL,
    "kind" "PhotoKind" NOT NULL,
    "storage_key" VARCHAR(255) NOT NULL,
    "mime_type" VARCHAR(64) NOT NULL,
    "size_bytes" INTEGER NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "order_photos_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notification_logs" (
    "id" UUID NOT NULL,
    "order_id" UUID NOT NULL,
    "owner_tailor_id" UUID NOT NULL,
    "channel" VARCHAR(32) NOT NULL,
    "recipient_last4" VARCHAR(4) NOT NULL,
    "message" VARCHAR(500) NOT NULL,
    "status" VARCHAR(32) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "notification_logs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "orders_qr_token_key" ON "orders"("qr_token");

-- CreateIndex
CREATE UNIQUE INDEX "orders_owner_tailor_id_client_draft_id_key" ON "orders"("owner_tailor_id", "client_draft_id");

-- CreateIndex
CREATE INDEX "order_photos_order_id_kind_idx" ON "order_photos"("order_id", "kind");

-- CreateIndex
CREATE INDEX "order_photos_owner_tailor_id_idx" ON "order_photos"("owner_tailor_id");

-- CreateIndex
CREATE INDEX "notification_logs_order_id_created_at_idx" ON "notification_logs"("order_id", "created_at");

-- AddForeignKey
ALTER TABLE "order_photos" ADD CONSTRAINT "order_photos_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notification_logs" ADD CONSTRAINT "notification_logs_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;
