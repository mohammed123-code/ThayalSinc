import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AppRole, DeletionRequestStatus, RoleStatus } from '@prisma/client';
import { RolesGuard } from '../common/guards/roles.guard';
import { AdminService } from './admin.service';
import { RoleDecision } from './dto/admin.dto';

describe('AdminService & RolesGuard', () => {
  const adminId = 'admin-1';

  const makeService = () => {
    const auditLogs: any[] = [];
    const prisma: any = {
      userRole: {
        findUnique: jest.fn(),
        update: jest.fn().mockImplementation(async ({ data }) => ({
          id: 'role-req-1',
          userId: 'user-sp',
          role: AppRole.SERVICE_PROVIDER,
          ...data,
        })),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      dataDeletionRequest: {
        findUnique: jest.fn(),
        update: jest.fn().mockImplementation(async ({ data }) => ({
          id: 'del-1',
          userId: 'user-del',
          ...data,
        })),
      },
      user: {
        update: jest.fn().mockResolvedValue({}),
      },
      customer: {
        findMany: jest.fn().mockResolvedValue([]),
        updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
      measurement: {
        deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
      order: {
        updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
      orderPhoto: {
        findMany: jest.fn().mockResolvedValue([]),
        deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
      auditLog: {
        create: jest.fn().mockImplementation(async ({ data }) => {
          auditLogs.push(data);
          return data;
        }),
      },
      $transaction: jest.fn().mockImplementation(async (fn) => fn(prisma)),
    };

    const audit: any = {
      log: jest.fn().mockImplementation(async (entry) => auditLogs.push(entry)),
      list: jest.fn(),
    };
    const photoStorage: any = {
      delete: jest.fn().mockResolvedValue(undefined),
    };

    return {
      service: new AdminService(prisma, audit, photoStorage),
      prisma,
      auditLogs,
    };
  };

  it('denies non-admin and pending SERVICE_PROVIDER in RolesGuard', () => {
    const reflector = new Reflector();
    jest
      .spyOn(reflector, 'getAllAndOverride')
      .mockReturnValue([AppRole.ADMIN]);
    const guard = new RolesGuard(reflector);

    const makeCtx = (activeRoles: AppRole[]) =>
      ({
        getHandler: () => ({}),
        getClass: () => ({}),
        switchToHttp: () => ({
          getRequest: () => ({ user: { id: 'u1', activeRoles } }),
        }),
      }) as any;

    expect(() => guard.canActivate(makeCtx([AppRole.CUSTOMER]))).toThrow(
      ForbiddenException,
    );
    expect(() => guard.canActivate(makeCtx([]))).toThrow(ForbiddenException);
    expect(guard.canActivate(makeCtx([AppRole.ADMIN]))).toBe(true);
  });

  it('approves pending SERVICE_PROVIDER request and logs audit entry', async () => {
    const { service, prisma, auditLogs } = makeService();
    prisma.userRole.findUnique.mockResolvedValue({
      id: 'role-req-1',
      userId: 'user-sp',
      role: AppRole.SERVICE_PROVIDER,
      status: RoleStatus.PENDING,
    });

    const updated = await service.resolveRoleRequest(adminId, 'role-req-1', {
      decision: RoleDecision.APPROVE,
      notes: 'Verified shop details',
    });

    expect(updated.status).toBe(RoleStatus.ACTIVE);
    expect(auditLogs).toHaveLength(1);
    expect(auditLogs[0].action).toBe('ROLE_APPROVE');
  });

  it('blocks completing deletion request with unlinked records until ownership is verified', async () => {
    const { service, prisma } = makeService();
    prisma.dataDeletionRequest.findUnique.mockResolvedValue({
      id: 'del-1',
      userId: 'user-del',
      status: DeletionRequestStatus.PENDING,
      includesUnlinkedRecords: true,
      unlinkedOwnershipVerified: false,
    });

    await expect(
      service.resolveDeletionRequest(adminId, 'del-1', {
        status: DeletionRequestStatus.COMPLETED,
        resolutionNotes: 'Trying without verification',
        unlinkedOwnershipVerified: false,
      }),
    ).rejects.toThrow(BadRequestException);
  });

  it('anonymizes user PII, revokes roles, and logs audit entry on COMPLETED deletion', async () => {
    const { service, prisma, auditLogs } = makeService();
    prisma.dataDeletionRequest.findUnique.mockResolvedValue({
      id: 'del-1',
      userId: 'user-del',
      status: DeletionRequestStatus.IN_REVIEW,
      includesUnlinkedRecords: true,
      unlinkedOwnershipVerified: false,
    });

    await service.resolveDeletionRequest(adminId, 'del-1', {
      status: DeletionRequestStatus.COMPLETED,
      resolutionNotes: 'Ownership verified via callback and record cleared',
      unlinkedOwnershipVerified: true,
    });

    const userUpdate = prisma.user.update.mock.calls[0][0].data;
    expect(userUpdate.phoneEncrypted).toBe('DELETED');
    expect(userUpdate.phoneHash.startsWith('deleted:user-del:')).toBe(true);
    expect(userUpdate.displayName).toBe('Deleted User');
    expect(userUpdate.isActive).toBe(false);
    expect(prisma.userRole.updateMany).toHaveBeenCalledTimes(1);
    expect(auditLogs[0].action).toBe('DELETION_RESOLVE');
  });
});
