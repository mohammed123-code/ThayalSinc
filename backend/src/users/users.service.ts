import {
  ConflictException,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { AppRole, AuditAction, DeletionRequestStatus, RoleStatus } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { AuthService } from '../auth/auth.service';
import { AuthUser } from '../common/types/auth-user';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateDeletionRequestDto,
  SelectRolesDto,
  SIGNUP_ALLOWED_ROLES,
  UpdateProfileDto,
} from './dto/user.dto';

@Injectable()
export class UsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly authService: AuthService,
    private readonly audit: AuditService,
  ) {}

  async getMe(userId: string): Promise<AuthUser> {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      include: { roles: true },
    });
    return this.authService.toAuthUser(user);
  }

  async updateMe(userId: string, dto: UpdateProfileDto): Promise<AuthUser> {
    const updated = await this.prisma.user.update({
      where: { id: userId },
      data: {
        ...(dto.displayName !== undefined ? { displayName: dto.displayName.trim() } : {}),
        ...(dto.preferredLanguage !== undefined ? { preferredLanguage: dto.preferredLanguage } : {}),
        ...(dto.unitPreference !== undefined ? { unitPreference: dto.unitPreference } : {}),
      },
      include: { roles: true },
    });

    await this.audit.log({
      actorUserId: userId,
      action: AuditAction.UPDATE,
      entityType: 'user',
      entityId: userId,
      metadata: {
        fields: Object.keys(dto),
      },
    });

    return this.authService.toAuthUser(updated);
  }

  /**
   * Assigns one or more signup-allowed roles to the current user.
   * - Allowed: CUSTOMER, HOME_TAILOR, ORG_OWNER (ACTIVE immediately)
   * - Allowed: SERVICE_PROVIDER (created as PENDING until ADMIN approves)
   * - Disallowed: ORG_TAILOR (invitation only), ADMIN (bootstrap CLI only)
   */
  async assignSignupRoles(userId: string, dto: SelectRolesDto): Promise<AuthUser> {
    const uniqueRoles = Array.from(new Set(dto.roles));

    for (const role of uniqueRoles) {
      if (!SIGNUP_ALLOWED_ROLES.includes(role)) {
        if (role === AppRole.ORG_TAILOR) {
          throw new ForbiddenException(
            'Organisation Tailor role is by invitation only.',
          );
        }
        throw new ForbiddenException(
          `Role ${role} cannot be requested at signup.`,
        );
      }
    }

    await this.prisma.$transaction(async (tx) => {
      for (const role of uniqueRoles) {
        const existing = await tx.userRole.findUnique({
          where: { userId_role: { userId, role } },
        });
        if (existing) {
          continue;
        }

        const isPendingApproval = role === AppRole.SERVICE_PROVIDER;
        await tx.userRole.create({
          data: {
            userId,
            role,
            status: isPendingApproval ? RoleStatus.PENDING : RoleStatus.ACTIVE,
            grantedAt: isPendingApproval ? null : new Date(),
          },
        });

        await tx.auditLog.create({
          data: {
            actorUserId: userId,
            action: AuditAction.ROLE_GRANT,
            entityType: 'user_role',
            entityId: `${userId}:${role}`,
            metadata: {
              role,
              status: isPendingApproval ? RoleStatus.PENDING : RoleStatus.ACTIVE,
            },
          },
        });
      }
    });

    return this.getMe(userId);
  }

  async createDeletionRequest(userId: string, dto: CreateDeletionRequestDto) {
    const existingOpen = await this.prisma.dataDeletionRequest.findFirst({
      where: {
        userId,
        status: {
          in: [DeletionRequestStatus.PENDING, DeletionRequestStatus.IN_REVIEW],
        },
      },
    });

    if (existingOpen) {
      throw new ConflictException(
        'You already have an open data deletion request.',
      );
    }

    const request = await this.prisma.dataDeletionRequest.create({
      data: {
        userId,
        reason: dto.reason?.trim() || null,
        includesUnlinkedRecords: dto.includesUnlinkedRecords ?? false,
        status: DeletionRequestStatus.PENDING,
      },
    });

    await this.audit.log({
      actorUserId: userId,
      action: AuditAction.DELETION_REQUEST,
      entityType: 'data_deletion_request',
      entityId: request.id,
      metadata: {
        includesUnlinkedRecords: request.includesUnlinkedRecords,
      },
    });

    return request;
  }

  async listMyDeletionRequests(userId: string) {
    return this.prisma.dataDeletionRequest.findMany({
      where: { userId },
      orderBy: { requestedAt: 'desc' },
    });
  }
}
