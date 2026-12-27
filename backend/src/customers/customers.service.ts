import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AuditAction, Customer } from '@prisma/client';
import { randomUUID } from 'crypto';
import { AuditService } from '../audit/audit.service';
import { CryptoService } from '../common/crypto/crypto.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  AddFamilyMemberDto,
  CreateCustomerDto,
  UpdateCustomerDto,
} from './dto/customer.dto';

export interface CustomerResponse {
  id: string;
  ownerTailorId: string;
  linkedUserId: string | null;
  familyGroupId: string;
  isFamilyPrimary: boolean;
  name: string;
  relationship: string | null;
  phone: string;
  phoneLast4: string;
  hasSmartphone: boolean;
  notes: string | null;
  measurementRecheckMonths: number;
  isArchived: boolean;
  createdAt: Date;
  updatedAt: Date;
}

@Injectable()
export class CustomersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly audit: AuditService,
  ) {}

  private toResponse(c: Customer): CustomerResponse {
    return {
      id: c.id,
      ownerTailorId: c.ownerTailorId,
      linkedUserId: c.linkedUserId,
      familyGroupId: c.familyGroupId,
      isFamilyPrimary: c.isFamilyPrimary,
      name: c.name,
      relationship: c.relationship,
      phone:
        c.phoneEncrypted === 'DELETED'
          ? 'DELETED'
          : this.crypto.decrypt(c.phoneEncrypted),
      phoneLast4: c.phoneLast4,
      hasSmartphone: c.hasSmartphone,
      notes: c.notesEncrypted ? this.crypto.decrypt(c.notesEncrypted) : null,
      measurementRecheckMonths: c.measurementRecheckMonths,
      isArchived: c.isArchived,
      createdAt: c.createdAt,
      updatedAt: c.updatedAt,
    };
  }

  async assertOwnedCustomer(
    tailorUserId: string,
    customerId: string,
  ): Promise<Customer> {
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
    });
    if (!customer) {
      throw new NotFoundException('Customer not found.');
    }
    if (customer.ownerTailorId !== tailorUserId) {
      throw new ForbiddenException('You do not have access to this customer.');
    }
    return customer;
  }

  async list(
    tailorUserId: string,
    options: { archived?: boolean } = {},
  ): Promise<CustomerResponse[]> {
    const rows = await this.prisma.customer.findMany({
      where: {
        ownerTailorId: tailorUserId,
        isArchived: options.archived ?? false,
      },
      orderBy: [{ name: 'asc' }, { createdAt: 'desc' }],
    });
    return rows.map((c) => this.toResponse(c));
  }

  async search(
    tailorUserId: string,
    query: string,
  ): Promise<CustomerResponse[]> {
    const trimmed = query.trim();
    if (!trimmed) {
      return this.list(tailorUserId);
    }

    const digitsOnly = trimmed.replace(/\D/g, '');
    const isPhoneQuery = digitsOnly.length >= 10 && /^[\d+\s-]+$/.test(trimmed);

    const rows = await this.prisma.customer.findMany({
      where: {
        ownerTailorId: tailorUserId,
        isArchived: false,
        ...(isPhoneQuery
          ? { phoneHash: this.crypto.hashPhone(trimmed) }
          : { name: { contains: trimmed, mode: 'insensitive' } }),
      },
      orderBy: { name: 'asc' },
    });

    return rows.map((c) => this.toResponse(c));
  }

  async create(
    tailorUserId: string,
    dto: CreateCustomerDto,
  ): Promise<CustomerResponse> {
    const normalizedPhone = this.crypto.normalizePhone(dto.phone);
    const phoneHash = this.crypto.hashPhone(normalizedPhone);
    const phoneEncrypted = this.crypto.encrypt(normalizedPhone);
    const phoneLast4 = this.crypto.extractLast4(normalizedPhone);
    const notesTrimmed = dto.notes?.trim();

    const created = await this.prisma.customer.create({
      data: {
        ownerTailorId: tailorUserId,
        familyGroupId: randomUUID(),
        isFamilyPrimary: true,
        name: dto.name.trim(),
        relationship: dto.relationship?.trim() || 'Self',
        phoneEncrypted,
        phoneHash,
        phoneLast4,
        hasSmartphone: dto.hasSmartphone ?? false,
        notesEncrypted: notesTrimmed ? this.crypto.encrypt(notesTrimmed) : null,
        measurementRecheckMonths: dto.measurementRecheckMonths ?? 6,
      },
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.CREATE,
      entityType: 'customer',
      entityId: created.id,
      metadata: { isFamilyPrimary: true },
    });

    return this.toResponse(created);
  }

  async getById(
    tailorUserId: string,
    customerId: string,
  ): Promise<{
    customer: CustomerResponse;
    familyMembers: CustomerResponse[];
  }> {
    const customer = await this.assertOwnedCustomer(tailorUserId, customerId);

    const familyRows = await this.prisma.customer.findMany({
      where: {
        ownerTailorId: tailorUserId,
        familyGroupId: customer.familyGroupId,
        isArchived: false,
      },
      orderBy: [{ isFamilyPrimary: 'desc' }, { name: 'asc' }],
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.VIEW,
      entityType: 'customer',
      entityId: customer.id,
    });

    return {
      customer: this.toResponse(customer),
      familyMembers: familyRows.map((c) => this.toResponse(c)),
    };
  }

  async update(
    tailorUserId: string,
    customerId: string,
    dto: UpdateCustomerDto,
  ): Promise<CustomerResponse> {
    await this.assertOwnedCustomer(tailorUserId, customerId);

    const data: Record<string, unknown> = {};
    if (dto.name !== undefined) data.name = dto.name.trim();
    if (dto.relationship !== undefined) {
      data.relationship = dto.relationship.trim() || null;
    }
    if (dto.hasSmartphone !== undefined) data.hasSmartphone = dto.hasSmartphone;
    if (dto.measurementRecheckMonths !== undefined) {
      data.measurementRecheckMonths = dto.measurementRecheckMonths;
    }
    if (dto.isArchived !== undefined) data.isArchived = dto.isArchived;

    if (dto.phone !== undefined) {
      const normalized = this.crypto.normalizePhone(dto.phone);
      data.phoneEncrypted = this.crypto.encrypt(normalized);
      data.phoneHash = this.crypto.hashPhone(normalized);
      data.phoneLast4 = this.crypto.extractLast4(normalized);
    }

    if (dto.notes !== undefined) {
      const trimmed = dto.notes.trim();
      data.notesEncrypted = trimmed ? this.crypto.encrypt(trimmed) : null;
    }

    const updated = await this.prisma.customer.update({
      where: { id: customerId },
      data,
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.UPDATE,
      entityType: 'customer',
      entityId: customerId,
      metadata: { fields: Object.keys(dto) },
    });

    return this.toResponse(updated);
  }

  async addFamilyMember(
    tailorUserId: string,
    primaryCustomerId: string,
    dto: AddFamilyMemberDto,
  ): Promise<CustomerResponse> {
    const primary = await this.assertOwnedCustomer(
      tailorUserId,
      primaryCustomerId,
    );
    const notesTrimmed = dto.notes?.trim();

    const created = await this.prisma.customer.create({
      data: {
        ownerTailorId: tailorUserId,
        familyGroupId: primary.familyGroupId,
        isFamilyPrimary: false,
        name: dto.name.trim(),
        relationship: dto.relationship?.trim() || 'Family',
        phoneEncrypted: primary.phoneEncrypted,
        phoneHash: primary.phoneHash,
        phoneLast4: primary.phoneLast4,
        hasSmartphone: dto.hasSmartphone ?? false,
        notesEncrypted: notesTrimmed ? this.crypto.encrypt(notesTrimmed) : null,
        measurementRecheckMonths:
          dto.measurementRecheckMonths ?? primary.measurementRecheckMonths,
      },
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.CREATE,
      entityType: 'customer',
      entityId: created.id,
      metadata: {
        familyGroupId: primary.familyGroupId,
        isFamilyPrimary: false,
      },
    });

    return this.toResponse(created);
  }

  async archive(
    tailorUserId: string,
    customerId: string,
  ): Promise<CustomerResponse> {
    await this.assertOwnedCustomer(tailorUserId, customerId);

    const archived = await this.prisma.customer.update({
      where: { id: customerId },
      data: { isArchived: true },
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.DELETE,
      entityType: 'customer',
      entityId: customerId,
      metadata: { archived: true },
    });

    return this.toResponse(archived);
  }
}
