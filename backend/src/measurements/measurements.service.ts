import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AuditAction, Measurement, MeasurementUnit } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { CryptoService } from '../common/crypto/crypto.service';
import { CustomersService } from '../customers/customers.service';
import { PrismaService } from '../prisma/prisma.service';
import { TemplatesService } from '../templates/templates.service';
import { CreateMeasurementDto } from './dto/measurement.dto';

export interface MeasurementResponse {
  id: string;
  customerId: string;
  templateId: string;
  recordedById: string;
  versionNumber: number;
  unitUsed: MeasurementUnit;
  values: Record<string, number>;
  notes: string | null;
  templateSnapshot: unknown;
  takenAt: Date;
  recheckDueAt: Date;
  isRecheckDue: boolean;
  createdAt: Date;
}

@Injectable()
export class MeasurementsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly audit: AuditService,
    private readonly customersService: CustomersService,
    private readonly templatesService: TemplatesService,
  ) {}

  /** Converts a numeric measurement map between inches and centimetres. */
  convertValues(
    values: Record<string, number>,
    fromUnit: MeasurementUnit,
    toUnit: MeasurementUnit,
  ): Record<string, number> {
    if (fromUnit === toUnit) return { ...values };
    const factor = fromUnit === MeasurementUnit.in ? 2.54 : 1 / 2.54;
    const converted: Record<string, number> = {};
    for (const [key, val] of Object.entries(values)) {
      converted[key] = Math.round(val * factor * 100) / 100;
    }
    return converted;
  }

  private addMonths(date: Date, months: number): Date {
    const result = new Date(date.getTime());
    result.setMonth(result.getMonth() + months);
    return result;
  }

  private toResponse(
    row: Measurement,
    displayUnit?: MeasurementUnit,
  ): MeasurementResponse {
    const rawValues = JSON.parse(
      this.crypto.decrypt(row.valuesEncrypted),
    ) as Record<string, number>;
    const values = displayUnit
      ? this.convertValues(rawValues, row.unitUsed, displayUnit)
      : rawValues;

    return {
      id: row.id,
      customerId: row.customerId,
      templateId: row.templateId,
      recordedById: row.recordedById,
      versionNumber: row.versionNumber,
      unitUsed: displayUnit ?? row.unitUsed,
      values,
      notes: row.notesEncrypted
        ? this.crypto.decrypt(row.notesEncrypted)
        : null,
      templateSnapshot: row.templateSnapshot,
      takenAt: row.takenAt,
      recheckDueAt: row.recheckDueAt,
      isRecheckDue: new Date() >= row.recheckDueAt,
      createdAt: row.createdAt,
    };
  }

  /**
   * Records a new dated measurement version. Never overwrites previous versions.
   * Enforces (customerId, templateId, versionNumber) uniqueness inside a transaction
   * and stores a templateSnapshot so future template edits never break old versions.
   */
  async createVersion(
    tailorUserId: string,
    customerId: string,
    dto: CreateMeasurementDto,
  ): Promise<MeasurementResponse> {
    const customer = await this.customersService.assertOwnedCustomer(
      tailorUserId,
      customerId,
    );
    const template = await this.templatesService.getAccessibleTemplate(
      tailorUserId,
      dto.templateId,
    );

    const sanitizedValues: Record<string, number> = {};
    for (const [key, val] of Object.entries(dto.values)) {
      if (typeof val !== 'number' || !Number.isFinite(val) || val <= 0) {
        throw new BadRequestException(
          `Measurement value for "${key}" must be a positive number.`,
        );
      }
      sanitizedValues[key] = Math.round(val * 100) / 100;
    }

    if (Object.keys(sanitizedValues).length === 0) {
      throw new BadRequestException('At least one measurement value is required.');
    }

    const takenAt = dto.takenAt ? new Date(dto.takenAt) : new Date();
    const recheckDueAt = this.addMonths(
      takenAt,
      customer.measurementRecheckMonths,
    );
    const templateSnapshot = {
      nameEn: template.nameEn,
      nameTa: template.nameTa,
      garmentCode: template.garmentCode,
      fields: template.fields.map((f) => ({
        fieldKey: f.fieldKey,
        labelEn: f.labelEn,
        labelTa: f.labelTa,
        sortOrder: f.sortOrder,
      })),
    };

    const valuesEncrypted = this.crypto.encrypt(
      JSON.stringify(sanitizedValues),
    );
    const notesTrimmed = dto.notes?.trim();
    const notesEncrypted = notesTrimmed
      ? this.crypto.encrypt(notesTrimmed)
      : null;

    const created = await this.prisma.$transaction(async (tx) => {
      const latest = await tx.measurement.findFirst({
        where: { customerId, templateId: template.id },
        orderBy: { versionNumber: 'desc' },
        select: { versionNumber: true },
      });
      const nextVersion = (latest?.versionNumber ?? 0) + 1;

      return tx.measurement.create({
        data: {
          customerId,
          templateId: template.id,
          recordedById: tailorUserId,
          versionNumber: nextVersion,
          unitUsed: dto.unitUsed,
          valuesEncrypted,
          notesEncrypted,
          templateSnapshot,
          takenAt,
          recheckDueAt,
        },
      });
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.CREATE,
      entityType: 'measurement',
      entityId: created.id,
      metadata: {
        customerId,
        templateId: template.id,
        versionNumber: created.versionNumber,
      },
    });

    return this.toResponse(created);
  }

  /** Latest measurement version per template for a given customer. */
  async getLatestForCustomer(
    tailorUserId: string,
    customerId: string,
    displayUnit?: MeasurementUnit,
  ): Promise<MeasurementResponse[]> {
    await this.customersService.assertOwnedCustomer(tailorUserId, customerId);

    const rows = await this.prisma.measurement.findMany({
      where: { customerId },
      orderBy: [{ templateId: 'asc' }, { versionNumber: 'desc' }],
    });

    const latestByTemplate = new Map<string, Measurement>();
    for (const row of rows) {
      if (!latestByTemplate.has(row.templateId)) {
        latestByTemplate.set(row.templateId, row);
      }
    }

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.VIEW,
      entityType: 'measurement_latest',
      entityId: customerId,
    });

    return Array.from(latestByTemplate.values()).map((r) =>
      this.toResponse(r, displayUnit),
    );
  }

  /** Full dated version history for a customer (optionally filtered by templateId). */
  async getHistoryForCustomer(
    tailorUserId: string,
    customerId: string,
    templateId?: string,
    displayUnit?: MeasurementUnit,
  ): Promise<MeasurementResponse[]> {
    await this.customersService.assertOwnedCustomer(tailorUserId, customerId);

    const rows = await this.prisma.measurement.findMany({
      where: {
        customerId,
        ...(templateId ? { templateId } : {}),
      },
      orderBy: [{ takenAt: 'desc' }, { versionNumber: 'desc' }],
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.VIEW,
      entityType: 'measurement_history',
      entityId: customerId,
      metadata: { templateId: templateId ?? null },
    });

    return rows.map((r) => this.toResponse(r, displayUnit));
  }

  async getById(
    tailorUserId: string,
    measurementId: string,
    displayUnit?: MeasurementUnit,
  ): Promise<MeasurementResponse> {
    const row = await this.prisma.measurement.findUnique({
      where: { id: measurementId },
      include: { customer: true },
    });
    if (!row) {
      throw new NotFoundException('Measurement not found.');
    }
    if (row.customer.ownerTailorId !== tailorUserId) {
      throw new ForbiddenException(
        'You do not have access to this measurement.',
      );
    }

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.VIEW,
      entityType: 'measurement',
      entityId: measurementId,
    });

    return this.toResponse(row, displayUnit);
  }

  /** Lists the tailor's customers whose latest measurement for any garment is past recheckDueAt. */
  async listRecheckDue(tailorUserId: string) {
    const now = new Date();
    const rows = await this.prisma.measurement.findMany({
      where: {
        customer: {
          ownerTailorId: tailorUserId,
          isArchived: false,
        },
      },
      include: {
        customer: {
          select: {
            id: true,
            name: true,
            phoneLast4: true,
            relationship: true,
          },
        },
      },
      orderBy: [{ customerId: 'asc' }, { templateId: 'asc' }, { versionNumber: 'desc' }],
    });

    const latestPerPair = new Map<string, typeof rows[number]>();
    for (const row of rows) {
      const key = `${row.customerId}:${row.templateId}`;
      if (!latestPerPair.has(key)) {
        latestPerPair.set(key, row);
      }
    }

    return Array.from(latestPerPair.values())
      .filter((r) => now >= r.recheckDueAt)
      .map((r) => ({
        measurementId: r.id,
        customerId: r.customerId,
        customerName: r.customer.name,
        phoneLast4: r.customer.phoneLast4,
        relationship: r.customer.relationship,
        templateId: r.templateId,
        templateSnapshot: r.templateSnapshot,
        versionNumber: r.versionNumber,
        takenAt: r.takenAt,
        recheckDueAt: r.recheckDueAt,
      }));
  }
}
