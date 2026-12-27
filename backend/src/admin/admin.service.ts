import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AuditAction,
  DeletionRequestStatus,
  Prisma,
  RoleStatus,
} from '@prisma/client';
import { randomBytes } from 'crypto';
import { AuditService } from '../audit/audit.service';
import { PhotoStorageService } from '../common/storage/photo-storage.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  ResolveDeletionRequestDto,
  ResolveRoleRequestDto,
  RoleDecision,
} from './dto/admin.dto';

@Injectable()
export class AdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly photoStorage: PhotoStorageService,
  ) {}

  async listRoleRequests(status: RoleStatus = RoleStatus.PENDING) {
    return this.prisma.userRole.findMany({
      where: { status },
      include: {
        user: {
          select: {
            id: true,
            displayName: true,
            phoneLast4: true,
            createdAt: true,
          },
        },
      },
      orderBy: { createdAt: 'asc' },
    });
  }

  async resolveRoleRequest(
    adminUserId: string,
    roleRequestId: string,
    dto: ResolveRoleRequestDto,
  ) {
    const existing = await this.prisma.userRole.findUnique({
      where: { id: roleRequestId },
    });
    if (!existing) {
      throw new NotFoundException('Role request not found.');
    }
    if (existing.status !== RoleStatus.PENDING) {
      throw new BadRequestException('Only pending role requests can be resolved.');
    }

    const isApprove = dto.decision === RoleDecision.APPROVE;
    const updated = await this.prisma.userRole.update({
      where: { id: roleRequestId },
      data: {
        status: isApprove ? RoleStatus.ACTIVE : RoleStatus.REJECTED,
        grantedBy: adminUserId,
        grantedAt: isApprove ? new Date() : null,
        notes: dto.notes?.trim() || null,
      },
    });

    await this.audit.log({
      actorUserId: adminUserId,
      action: isApprove ? AuditAction.ROLE_APPROVE : AuditAction.ROLE_REJECT,
      entityType: 'user_role',
      entityId: updated.id,
      metadata: {
        targetUserId: updated.userId,
        role: updated.role,
        decision: dto.decision,
      },
    });

    return updated;
  }

  async listDeletionRequests(status?: DeletionRequestStatus) {
    return this.prisma.dataDeletionRequest.findMany({
      where: status ? { status } : undefined,
      include: {
        user: {
          select: {
            id: true,
            displayName: true,
            phoneLast4: true,
            deletedAt: true,
          },
        },
      },
      orderBy: { requestedAt: 'asc' },
    });
  }

  /**
   * Resolves a data deletion request.
   * - Requires resolution notes.
   * - If the request includes unlinked records, an admin MUST verify ownership
   *   (unlinkedOwnershipVerified === true) before marking it COMPLETED.
   * - On COMPLETED in Phase 1: anonymizes the user's PII, deactivates the account,
   *   and revokes all roles.
   * - Phase 2 extension point: also delete/anonymize the user's linked customer
   *   records, measurements, notes, and link requests without erasing other
   *   family members who share the same phone number.
   */
  async resolveDeletionRequest(
    adminUserId: string,
    requestId: string,
    dto: ResolveDeletionRequestDto,
  ) {
    const existing = await this.prisma.dataDeletionRequest.findUnique({
      where: { id: requestId },
    });
    if (!existing) {
      throw new NotFoundException('Deletion request not found.');
    }

    if (
      existing.status === DeletionRequestStatus.COMPLETED ||
      existing.status === DeletionRequestStatus.REJECTED
    ) {
      throw new BadRequestException('This deletion request is already closed.');
    }

    const notes = dto.resolutionNotes.trim();
    if (!notes) {
      throw new BadRequestException('Resolution notes are required.');
    }

    if (
      dto.status === DeletionRequestStatus.COMPLETED &&
      existing.includesUnlinkedRecords &&
      dto.unlinkedOwnershipVerified !== true
    ) {
      throw new BadRequestException(
        'Unlinked record ownership must be verified by an admin before completing this deletion request.',
      );
    }

    const isFinal =
      dto.status === DeletionRequestStatus.COMPLETED ||
      dto.status === DeletionRequestStatus.REJECTED;

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.dataDeletionRequest.update({
        where: { id: requestId },
        data: {
          status: dto.status,
          resolutionNotes: notes,
          unlinkedOwnershipVerified:
            dto.unlinkedOwnershipVerified ?? existing.unlinkedOwnershipVerified,
          resolvedBy: isFinal ? adminUserId : existing.resolvedBy,
          resolvedAt: isFinal ? new Date() : existing.resolvedAt,
        },
      });

      if (dto.status === DeletionRequestStatus.COMPLETED) {
        const anonymizedHash = `deleted:${existing.userId}:${randomBytes(16).toString('hex')}`;
        await tx.user.update({
          where: { id: existing.userId },
          data: {
            firebaseUid: null,
            phoneEncrypted: 'DELETED',
            phoneHash: anonymizedHash,
            phoneLast4: '0000',
            displayName: 'Deleted User',
            isActive: false,
            deletedAt: new Date(),
          },
        });

        await tx.userRole.updateMany({
          where: {
            userId: existing.userId,
            status: { in: [RoleStatus.ACTIVE, RoleStatus.PENDING] },
          },
          data: {
            status: RoleStatus.REVOKED,
            revokedAt: new Date(),
          },
        });

        // Phase 2A deletion: erase/anonymise ONLY this user's linked customer
        // records (+ any explicitly admin-verified unlinked record IDs),
        // their measurements and notes — NEVER other family members sharing the phone.
        const targetIds = new Set<string>();
        const linkedCustomers = await tx.customer.findMany({
          where: { linkedUserId: existing.userId },
          select: { id: true },
        });
        for (const c of linkedCustomers) {
          targetIds.add(c.id);
        }

        if (
          existing.includesUnlinkedRecords &&
          dto.unlinkedOwnershipVerified === true &&
          dto.unlinkedCustomerIds &&
          dto.unlinkedCustomerIds.length > 0
        ) {
          for (const id of dto.unlinkedCustomerIds) {
            targetIds.add(id);
          }
        }

        if (targetIds.size > 0) {
          const ids = Array.from(targetIds);

          // Delete order photos from private storage & DB for this customer's orders.
          const orderPhotos = await tx.orderPhoto.findMany({
            where: { order: { customerId: { in: ids } } },
            select: { id: true, storageKey: true },
          });
          for (const photo of orderPhotos) {
            await this.photoStorage.delete(photo.storageKey);
          }
          if (orderPhotos.length > 0) {
            await tx.orderPhoto.deleteMany({
              where: { id: { in: orderPhotos.map((p) => p.id) } },
            });
          }

          // Scrub personal data from orders (notes & measurement snapshot) while
          // preserving non-PII financial ledger records (pricePaise, payments).
          await tx.order.updateMany({
            where: { customerId: { in: ids } },
            data: {
              measurementId: null,
              measurementSnapshotEncrypted: null,
              notesEncrypted: null,
            },
          });

          await tx.measurement.deleteMany({
            where: { customerId: { in: ids } },
          });

          for (const custId of ids) {
            await tx.customer.updateMany({
              where: { id: custId },
              data: {
                linkedUserId: null,
                name: 'Deleted Customer',
                relationship: null,
                phoneEncrypted: 'DELETED',
                phoneHash: `deleted:customer:${custId}:${randomBytes(8).toString('hex')}`,
                phoneLast4: '0000',
                notesEncrypted: null,
                isArchived: true,
              },
            });
          }
        }
      }

      await tx.auditLog.create({
        data: {
          actorUserId: adminUserId,
          action: AuditAction.DELETION_RESOLVE,
          entityType: 'data_deletion_request',
          entityId: updated.id,
          metadata: {
            targetUserId: existing.userId,
            status: dto.status,
            includesUnlinkedRecords: existing.includesUnlinkedRecords,
            unlinkedOwnershipVerified: updated.unlinkedOwnershipVerified,
          },
        },
      });

      return updated;
    });
  }

  async listAuditLogs(limit?: number, offset?: number) {
    return this.audit.list(limit, offset);
  }
}
