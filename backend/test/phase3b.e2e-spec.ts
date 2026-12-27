import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import {
  AppRole,
  DeletionRequestStatus,
  OrderStatus,
  PaymentType,
  PhotoKind,
  RoleStatus,
} from '@prisma/client';
import { promises as fs } from 'fs';
import * as path from 'path';
import request from 'supertest';
import { PrismaService } from '../src/prisma/prisma.service';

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

// Minimal valid 1x1 PNG bytes
const TINY_PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  'base64',
);

describeE2E('Phase 3B E2E (photos, QR tag, mock pickup SMS, offline drafts, deletion)', () => {
  let app: INestApplication;
  let prisma: PrismaService;

  let tailorAToken: string;
  let tailorBToken: string;
  let customerUserToken: string;
  let customerUserId: string;
  let adminToken: string;

  async function loginDevUser(phone: string, roles: AppRole[]) {
    const otp = await request(app.getHttpServer())
      .post('/api/v1/auth/dev/send-otp')
      .send({ phone })
      .expect(201);

    const verified = await request(app.getHttpServer())
      .post('/api/v1/auth/dev/verify-otp')
      .send({ phone, code: otp.body.devCode })
      .expect(201);

    const token = verified.body.token as string;
    const userId = verified.body.user.id as string;

    if (roles.includes(AppRole.ADMIN)) {
      await prisma.userRole.create({
        data: {
          userId,
          role: AppRole.ADMIN,
          status: RoleStatus.ACTIVE,
          grantedAt: new Date(),
        },
      });
    } else if (roles.length > 0) {
      await request(app.getHttpServer())
        .post('/api/v1/users/me/roles')
        .set('Authorization', `Bearer ${token}`)
        .send({ roles })
        .expect(201);
    }

    return { token, userId };
  }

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
    process.env.OTP_MAX_SENDS_PER_HOUR = '15';
    process.env.OTP_RESEND_COOLDOWN_SECONDS = '1';
    process.env.OTP_MAX_VERIFY_ATTEMPTS = '5';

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

    await prisma.notificationLog.deleteMany();
    await prisma.orderPhoto.deleteMany();
    await prisma.payment.deleteMany();
    await prisma.orderStatusHistory.deleteMany();
    await prisma.order.deleteMany();
    await prisma.measurement.deleteMany();
    await prisma.customer.deleteMany();
    await prisma.auditLog.deleteMany();
    await prisma.dataDeletionRequest.deleteMany();
    await prisma.otpChallenge.deleteMany();
    await prisma.userRole.deleteMany();
    await prisma.user.deleteMany();

    tailorAToken = (await loginDevUser('+919611111111', [AppRole.HOME_TAILOR])).token;
    tailorBToken = (await loginDevUser('+919622222222', [AppRole.HOME_TAILOR])).token;
    const cU = await loginDevUser('+919633333333', [AppRole.CUSTOMER]);
    customerUserToken = cU.token;
    customerUserId = cU.userId;
    adminToken = (await loginDevUser('+919699999999', [AppRole.ADMIN])).token;
  }, 30000);

  afterAll(async () => {
    if (prisma) {
      await prisma.notificationLog.deleteMany();
      await prisma.orderPhoto.deleteMany();
      await prisma.payment.deleteMany();
      await prisma.orderStatusHistory.deleteMany();
      await prisma.order.deleteMany();
      await prisma.measurement.deleteMany();
      await prisma.customer.deleteMany();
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

  it('handles private photos, QR lookup auth, mock ready SMS, offline draft idempotency, and photo deletion', async () => {
    const custRes = await request(app.getHttpServer())
      .post('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ name: 'Meenakshi', phone: '+919633333333', hasSmartphone: true })
      .expect(201);
    const custId = custRes.body.id as string;
    await prisma.customer.update({
      where: { id: custId },
      data: { linkedUserId: customerUserId },
    });

    // 1) Offline draft idempotency: retrying same clientDraftId returns existing order without duplicate
    const draftPayload = {
      customerId: custId,
      clientDraftId: 'draft-uuid-1234',
      garmentType: 'Blouse',
      dueDate: new Date().toISOString(),
      pricePaise: 90000,
      advancePaise: 30000,
    };

    const firstCreate = await request(app.getHttpServer())
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send(draftPayload)
      .expect(201);

    const retryCreate = await request(app.getHttpServer())
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send(draftPayload)
      .expect(201);

    expect(retryCreate.body.id).toBe(firstCreate.body.id);
    const orderId = firstCreate.body.id as string;
    const qrToken = firstCreate.body.qrToken as string;
    expect(qrToken).toBeTruthy();

    // Invalid refund (> 30000 paid) is blocked
    await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/payments`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ amountPaise: 50000, paymentType: PaymentType.REFUND })
      .expect(400);

    // 2) QR lookup requires login and ownership
    await request(app.getHttpServer())
      .get(`/api/v1/orders/qr/${qrToken}`)
      .expect(401);

    await request(app.getHttpServer())
      .get(`/api/v1/orders/qr/${qrToken}`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(403);

    const qrRes = await request(app.getHttpServer())
      .get(`/api/v1/orders/qr/${qrToken}`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(qrRes.body.id).toBe(orderId);

    // 3) Upload cloth photo (rejects non-image, accepts PNG, denies other tailors)
    await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/photos`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .field('kind', PhotoKind.CLOTH)
      .attach('file', Buffer.from('not an image'), {
        filename: 'bad.txt',
        contentType: 'text/plain',
      })
      .expect(400);

    const uploadRes = await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/photos`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .field('kind', PhotoKind.CLOTH)
      .attach('file', TINY_PNG, {
        filename: 'cloth.png',
        contentType: 'image/png',
      })
      .expect(201);

    const photoId = uploadRes.body.id as string;
    const storageKey = uploadRes.body.storageKey as string;
    const diskPath = path.resolve(process.cwd(), 'uploads', storageKey);
    const statBefore = await fs.stat(diskPath);
    expect(statBefore.size).toBe(TINY_PNG.length);

    // Private photo access check
    await request(app.getHttpServer())
      .get(`/api/v1/orders/${orderId}/photos/${photoId}/file`)
      .expect(401);

    await request(app.getHttpServer())
      .get(`/api/v1/orders/${orderId}/photos/${photoId}/file`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(403);

    await request(app.getHttpServer())
      .get(`/api/v1/orders/${orderId}/photos/${photoId}/file`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);

    // 4) Ready-for-pickup mock SMS
    await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/notify-ready`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(400); // Not READY yet

    await request(app.getHttpServer())
      .patch(`/api/v1/orders/${orderId}/status`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ status: OrderStatus.READY })
      .expect(200);

    const notifyRes = await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/notify-ready`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(201);
    expect(notifyRes.body.channel).toBe('SMS_MOCK');
    expect(notifyRes.body.status).toBe('MOCK_SENT');
    expect(notifyRes.body.recipientLast4).toBe('3333');

    // 5) Data deletion removes order photos from DB and disk
    const delReq = await request(app.getHttpServer())
      .post('/api/v1/users/me/deletion-request')
      .set('Authorization', `Bearer ${customerUserToken}`)
      .send({ reason: 'Erase everything including photos' })
      .expect(201);

    await request(app.getHttpServer())
      .patch(`/api/v1/admin/deletion-requests/${delReq.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        status: DeletionRequestStatus.COMPLETED,
        resolutionNotes: 'Erased customer, measurements, order PII and photos',
      })
      .expect(200);

    const remainingPhotos = await prisma.orderPhoto.findMany({
      where: { orderId },
    });
    expect(remainingPhotos).toHaveLength(0);

    await expect(fs.stat(diskPath)).rejects.toThrow();
  });
});
