-- CreateTable
CREATE TABLE "customers" (
    "id" UUID NOT NULL,
    "owner_tailor_id" UUID NOT NULL,
    "linked_user_id" UUID,
    "family_group_id" UUID NOT NULL,
    "is_family_primary" BOOLEAN NOT NULL DEFAULT true,
    "name" VARCHAR(120) NOT NULL,
    "relationship" VARCHAR(60),
    "phone_encrypted" TEXT NOT NULL,
    "phone_hash" TEXT NOT NULL,
    "phone_last4" VARCHAR(4) NOT NULL,
    "has_smartphone" BOOLEAN NOT NULL DEFAULT false,
    "notes_encrypted" TEXT,
    "measurement_recheck_months" INTEGER NOT NULL DEFAULT 6,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "customers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "measurement_templates" (
    "id" UUID NOT NULL,
    "owner_tailor_id" UUID,
    "name_en" VARCHAR(100) NOT NULL,
    "name_ta" VARCHAR(100) NOT NULL,
    "garment_code" VARCHAR(50) NOT NULL,
    "is_system" BOOLEAN NOT NULL DEFAULT false,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "measurement_templates_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "measurement_template_fields" (
    "id" UUID NOT NULL,
    "template_id" UUID NOT NULL,
    "field_key" VARCHAR(64) NOT NULL,
    "label_en" VARCHAR(100) NOT NULL,
    "label_ta" VARCHAR(100) NOT NULL,
    "sort_order" INTEGER NOT NULL DEFAULT 0,
    "is_required" BOOLEAN NOT NULL DEFAULT false,
    "is_custom" BOOLEAN NOT NULL DEFAULT false,
    "is_active" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "measurement_template_fields_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "measurements" (
    "id" UUID NOT NULL,
    "customer_id" UUID NOT NULL,
    "template_id" UUID NOT NULL,
    "recorded_by_id" UUID NOT NULL,
    "version_number" INTEGER NOT NULL,
    "unit_used" "MeasurementUnit" NOT NULL,
    "values_encrypted" TEXT NOT NULL,
    "notes_encrypted" TEXT,
    "template_snapshot" JSONB NOT NULL,
    "taken_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "recheck_due_at" TIMESTAMP(3) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "measurements_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "customers_owner_tailor_id_is_archived_idx" ON "customers"("owner_tailor_id", "is_archived");

-- CreateIndex
CREATE INDEX "customers_owner_tailor_id_phone_hash_idx" ON "customers"("owner_tailor_id", "phone_hash");

-- CreateIndex
CREATE INDEX "customers_family_group_id_idx" ON "customers"("family_group_id");

-- CreateIndex
CREATE INDEX "customers_linked_user_id_idx" ON "customers"("linked_user_id");

-- CreateIndex
CREATE INDEX "measurement_templates_owner_tailor_id_is_active_idx" ON "measurement_templates"("owner_tailor_id", "is_active");

-- CreateIndex
CREATE INDEX "measurement_templates_is_system_garment_code_idx" ON "measurement_templates"("is_system", "garment_code");

-- CreateIndex
CREATE INDEX "measurement_template_fields_template_id_is_active_sort_orde_idx" ON "measurement_template_fields"("template_id", "is_active", "sort_order");

-- CreateIndex
CREATE UNIQUE INDEX "measurement_template_fields_template_id_field_key_key" ON "measurement_template_fields"("template_id", "field_key");

-- CreateIndex
CREATE INDEX "measurements_customer_id_template_id_version_number_idx" ON "measurements"("customer_id", "template_id", "version_number");

-- CreateIndex
CREATE INDEX "measurements_recheck_due_at_idx" ON "measurements"("recheck_due_at");

-- CreateIndex
CREATE UNIQUE INDEX "measurements_customer_id_template_id_version_number_key" ON "measurements"("customer_id", "template_id", "version_number");

-- AddForeignKey
ALTER TABLE "customers" ADD CONSTRAINT "customers_owner_tailor_id_fkey" FOREIGN KEY ("owner_tailor_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "customers" ADD CONSTRAINT "customers_linked_user_id_fkey" FOREIGN KEY ("linked_user_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "measurement_templates" ADD CONSTRAINT "measurement_templates_owner_tailor_id_fkey" FOREIGN KEY ("owner_tailor_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "measurement_template_fields" ADD CONSTRAINT "measurement_template_fields_template_id_fkey" FOREIGN KEY ("template_id") REFERENCES "measurement_templates"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "measurements" ADD CONSTRAINT "measurements_customer_id_fkey" FOREIGN KEY ("customer_id") REFERENCES "customers"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "measurements" ADD CONSTRAINT "measurements_template_id_fkey" FOREIGN KEY ("template_id") REFERENCES "measurement_templates"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "measurements" ADD CONSTRAINT "measurements_recorded_by_id_fkey" FOREIGN KEY ("recorded_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
