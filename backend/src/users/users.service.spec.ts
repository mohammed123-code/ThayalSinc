import { ConflictException, ForbiddenException } from '@nestjs/common';
import { AppRole, DeletionRequestStatus, RoleStatus } from '@prisma/client';
import { UsersService } from './users.service';

describe('UsersService (multi-role signup & deletion requests)', () => {
  const userId = '11111111-1111-1111-1111-111111111111';

  const makeMocks = () => {
    const createdRoles: any[] = [];
    const auditLogs: any[] = [];

    const prisma: any = {
      user: {
        findUniqueOrThrow: jest.fn().mockImplementation(async () => ({
          id: userId,
          firebaseUid: null,
          phoneLast4: '3210',
          displayName: 'Meera',
          preferredLanguage: 'en',
          unitPreference: 'in',
          roles: createdRoles.map((r) => ({ role: r.role, status: r.status })),
        })),
        update: jest.fn(),
      },
      userRole: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockImplementation(async ({ data }) => {
          createdRoles.push(data);
          return data;
        }),
      },
      auditLog: {
        create: jest.fn().mockImplementation(async ({ data }) => {
          auditLogs.push(data);
          return data;
        }),
      },
      dataDeletionRequest: {
        findFirst: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockImplementation(async ({ data }) => ({
          id: 'del-1',
          ...data,
        })),
      },
      $transaction: jest.fn().mockImplementation(async (fn) => fn(prisma)),
    };

    const authService: any = {
      toAuthUser: jest.fn((u: any) => ({
        ...u,
        activeRoles: u.roles
          .filter((r: any) => r.status === RoleStatus.ACTIVE)
          .map((r: any) => r.role),
      })),
    };

    const audit: any = {
      log: jest.fn().mockImplementation(async (entry) => auditLogs.push(entry)),
    };

    return {
      service: new UsersService(prisma, authService, audit),
      prisma,
      createdRoles,
      auditLogs,
    };
  };

  it('allows multiple signup roles and marks SERVICE_PROVIDER as PENDING', async () => {
    const { service, createdRoles } = makeMocks();
    const result = await service.assignSignupRoles(userId, {
      roles: [
        AppRole.CUSTOMER,
        AppRole.HOME_TAILOR,
        AppRole.ORG_OWNER,
        AppRole.SERVICE_PROVIDER,
      ],
    });

    expect(createdRoles).toHaveLength(4);
    expect(result.activeRoles).toEqual([
      AppRole.CUSTOMER,
      AppRole.HOME_TAILOR,
      AppRole.ORG_OWNER,
    ]);
    const sp = result.roles.find((r) => r.role === AppRole.SERVICE_PROVIDER);
    expect(sp?.status).toBe(RoleStatus.PENDING);
  });

  it('rejects ORG_TAILOR at signup (invitation only)', async () => {
    const { service } = makeMocks();
    await expect(
      service.assignSignupRoles(userId, { roles: [AppRole.ORG_TAILOR] }),
    ).rejects.toThrow(ForbiddenException);
  });

  it('rejects ADMIN at signup', async () => {
    const { service } = makeMocks();
    await expect(
      service.assignSignupRoles(userId, { roles: [AppRole.ADMIN] }),
    ).rejects.toThrow(ForbiddenException);
  });

  it('prevents duplicate open deletion requests', async () => {
    const { service, prisma } = makeMocks();
    prisma.dataDeletionRequest.findFirst.mockResolvedValue({
      id: 'open-1',
      status: DeletionRequestStatus.PENDING,
    });

    await expect(
      service.createDeletionRequest(userId, { reason: 'Leaving app' }),
    ).rejects.toThrow(ConflictException);
  });
});
