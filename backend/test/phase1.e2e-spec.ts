import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { AppRole, DeletionRequestStatus, RoleStatus } from '@prisma/client';
import request from 'supertest';
import { CryptoService } from '../src/common/crypto/crypto.service';
import { PrismaService } from '../src/prisma/prisma.service';

/**
 * Phase 1 End-to-End Tests (Login, Multi-Role Permissions, Admin & Deletion)
 *
 * Runs ONLY against a separate test database via TEST_DATABASE_URL.
 * Refuses to run if the database name does not contain "test".
 */
const testDbUrl =
  process.env.TEST_DATABASE_URL ?? process.env.DATABASE_URL_TEST ?? '';

function isSafeTestDatabase(url: string): boolean {
  if (!url) return false;
  try {
    const parsed = new URL(url);
    return parsed.pathname.toLowerCase().includes('test');
  } catch {
    return false;
  }
}

const describeE2E = isSafeTestDatabase(testDbUrl) ? describe : describe.skip;

describeE2E('Phase 1 E2E (login & role permissions against test DB)', () => {
  let app: INestApplication;
  let prisma: PrismaService;
  let crypto: CryptoService;

  const userPhone = '+919000000101';
  const adminPhone = '+919000000999';

  beforeAll(async () => {
    process.env.NODE_ENV = 'test';
    process.env.DATABASE_URL = testDbUrl;
    process.env.ENABLE_MOCK_OTP = 'true';
    process.env.DATA_ENCRYPTION_KEY =
      process.env.DATA_ENCRYPTION_KEY ??
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    process.env.PHONE_HASH_SECRET =
      process.env.PHONE_HASH_SECRET ?? 'e2e-test-hmac-secret-at-least-32-chars';
    process.env.DEV_JWT_SECRET =
      process.env.DEV_JWT_SECRET ?? 'e2e-test-dev-jwt-secret-at-least-24';
    process.env.OTP_MAX_SENDS_PER_HOUR = '5';
    process.env.OTP_RESEND_COOLDOWN_SECONDS = '60';
    process.env.OTP_MAX_VERIFY_ATTEMPTS = '5';

    // Import AppModule AFTER setting env vars so AuthModule.register() mounts DevOtpController.
    const { AppModule } = await import('../src/app.module');

    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.setGlobalPrefix('api/v1');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();

    prisma = app.get(PrismaService);
    crypto = app.get(CryptoService);

    // Clean test tables before suite starts.
    await prisma.auditLog.deleteMany();
    await prisma.dataDeletionRequest.deleteMany();
    await prisma.otpChallenge.deleteMany();
    await prisma.userRole.deleteMany();
    await prisma.user.deleteMany();
  }, 30000);

  afterAll(async () => {
    if (prisma) {
      await prisma.auditLog.deleteMany();
      await prisma.dataDeletionRequest.deleteMany();
      await prisma.otpChallenge.deleteMany();
      await prisma.userRole.deleteMany();
      await prisma.user.deleteMany();
    }
    if (app) {
      await app.close();
    }
  });

  it('GET /api/v1/health reports database ok', async () => {
    const res = await request(app.getHttpServer())
      .get('/api/v1/health')
      .expect(200);

    expect(res.body.status).toBe('ok');
    expect(res.body.database).toBe('ok');
  });

  it('denies unauthenticated requests to protected routes', async () => {
    await request(app.getHttpServer()).get('/api/v1/users/me').expect(401);
    await request(app.getHttpServer())
      .get('/api/v1/admin/role-requests')
      .expect(401);
    await request(app.getHttpServer())
      .get('/api/v1/admin/deletion-requests')
      .expect(401);
  });

  it('completes login, enforces OTP cooldown, multi-role rules, admin approval, and deletion', async () => {
    // 1) Send OTP
    const sendRes = await request(app.getHttpServer())
      .post('/api/v1/auth/dev/send-otp')
      .send({ phone: userPhone })
      .expect(201);

    expect(sendRes.body.sent).toBe(true);
    expect(sendRes.body.devCode).toMatch(/^\d{6}$/);

    // 2) Immediate resend hits rate-limit cooldown (429)
    await request(app.getHttpServer())
      .post('/api/v1/auth/dev/send-otp')
      .send({ phone: userPhone })
      .expect(429);

    // 3) Invalid OTP fails with 401
    await request(app.getHttpServer())
      .post('/api/v1/auth/dev/verify-otp')
      .send({ phone: userPhone, code: '000000' })
      .expect(401);

    // 4) Valid OTP logs user in with encrypted phone in DB
    const verifyRes = await request(app.getHttpServer())
      .post('/api/v1/auth/dev/verify-otp')
      .send({ phone: userPhone, code: sendRes.body.devCode })
      .expect(201);

    const userToken = verifyRes.body.token as string;
    const userId = verifyRes.body.user.id as string;
    expect(userToken).toBeTruthy();
    expect(verifyRes.body.needsRoleSelection).toBe(true);

    const storedUser = await prisma.user.findUniqueOrThrow({
      where: { id: userId },
    });
    expect(storedUser.phoneEncrypted.startsWith('v1:')).toBe(true);
    expect(storedUser.phoneEncrypted).not.toContain(userPhone);
    expect(crypto.decrypt(storedUser.phoneEncrypted)).toBe(userPhone);

    // 5) Disallowed roles at signup are forbidden
    await request(app.getHttpServer())
      .post('/api/v1/users/me/roles')
      .set('Authorization', `Bearer ${userToken}`)
      .send({ roles: [AppRole.ORG_TAILOR] })
      .expect(403);

    await request(app.getHttpServer())
      .post('/api/v1/users/me/roles')
      .set('Authorization', `Bearer ${userToken}`)
      .send({ roles: [AppRole.ADMIN] })
      .expect(403);

    // 6) Multi-role signup: CUSTOMER, HOME_TAILOR active; SERVICE_PROVIDER pending
    const rolesRes = await request(app.getHttpServer())
      .post('/api/v1/users/me/roles')
      .set('Authorization', `Bearer ${userToken}`)
      .send({
        roles: [
          AppRole.CUSTOMER,
          AppRole.HOME_TAILOR,
          AppRole.SERVICE_PROVIDER,
        ],
      })
      .expect(201);

    expect(rolesRes.body.activeRoles).toEqual(
      expect.arrayContaining([AppRole.CUSTOMER, AppRole.HOME_TAILOR]),
    );
    expect(rolesRes.body.activeRoles).not.toContain(AppRole.SERVICE_PROVIDER);
    const spEntry = rolesRes.body.roles.find(
      (r: { role: string }) => r.role === AppRole.SERVICE_PROVIDER,
    );
    expect(spEntry.status).toBe(RoleStatus.PENDING);

    // 7) Non-admin user is denied admin routes
    await request(app.getHttpServer())
      .get('/api/v1/admin/role-requests')
      .set('Authorization', `Bearer ${userToken}`)
      .expect(403);

    await request(app.getHttpServer())
      .get('/api/v1/admin/deletion-requests')
      .set('Authorization', `Bearer ${userToken}`)
      .expect(403);

    // 8) Seed an ADMIN via DB (mirrors CLI bootstrap) & login
    const adminOtp = await request(app.getHttpServer())
      .post('/api/v1/auth/dev/send-otp')
      .send({ phone: adminPhone })
      .expect(201);
    const adminLogin = await request(app.getHttpServer())
      .post('/api/v1/auth/dev/verify-otp')
      .send({ phone: adminPhone, code: adminOtp.body.devCode })
      .expect(201);
    const adminToken = adminLogin.body.token as string;
    const adminId = adminLogin.body.user.id as string;

    await prisma.userRole.create({
      data: {
        userId: adminId,
        role: AppRole.ADMIN,
        status: RoleStatus.ACTIVE,
        grantedAt: new Date(),
      },
    });

    // 9) Admin approves pending SERVICE_PROVIDER request
    const pendingList = await request(app.getHttpServer())
      .get('/api/v1/admin/role-requests')
      .set('Authorization', `Bearer ${adminToken}`)
      .expect(200);

    const pendingSp = pendingList.body.find(
      (r: { userId: string; role: string }) =>
        r.userId === userId && r.role === AppRole.SERVICE_PROVIDER,
    );
    expect(pendingSp).toBeTruthy();

    await request(app.getHttpServer())
      .patch(`/api/v1/admin/role-requests/${pendingSp.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ decision: 'APPROVE', notes: 'Verified in E2E' })
      .expect(200);

    const meAfterApprove = await request(app.getHttpServer())
      .get('/api/v1/users/me')
      .set('Authorization', `Bearer ${userToken}`)
      .expect(200);
    expect(meAfterApprove.body.activeRoles).toContain(AppRole.SERVICE_PROVIDER);

    // 10) User submits deletion request including unlinked records
    const delRes = await request(app.getHttpServer())
      .post('/api/v1/users/me/deletion-request')
      .set('Authorization', `Bearer ${userToken}`)
      .send({ reason: 'E2E deletion test', includesUnlinkedRecords: true })
      .expect(201);

    // Admin CANNOT complete without verifying unlinked ownership
    await request(app.getHttpServer())
      .patch(`/api/v1/admin/deletion-requests/${delRes.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        status: DeletionRequestStatus.COMPLETED,
        resolutionNotes: 'Missing verification flag',
        unlinkedOwnershipVerified: false,
      })
      .expect(400);

    // Admin completes WITH ownership verification -> user anonymised & locked out
    await request(app.getHttpServer())
      .patch(`/api/v1/admin/deletion-requests/${delRes.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        status: DeletionRequestStatus.COMPLETED,
        resolutionNotes: 'Ownership verified in E2E',
        unlinkedOwnershipVerified: true,
      })
      .expect(200);

    const deletedUser = await prisma.user.findUniqueOrThrow({
      where: { id: userId },
    });
    expect(deletedUser.phoneEncrypted).toBe('DELETED');
    expect(deletedUser.displayName).toBe('Deleted User');
    expect(deletedUser.isActive).toBe(false);
    expect(deletedUser.deletedAt).not.toBeNull();

    // Old token for deleted user is immediately denied
    await request(app.getHttpServer())
      .get('/api/v1/users/me')
      .set('Authorization', `Bearer ${userToken}`)
      .expect(401);

    // Audit log recorded role grant, approval, deletion request & resolution
    const audits = await request(app.getHttpServer())
      .get('/api/v1/admin/audit-logs')
      .set('Authorization', `Bearer ${adminToken}`)
      .expect(200);
    expect(audits.body.total).toBeGreaterThanOrEqual(4);
  });
});
