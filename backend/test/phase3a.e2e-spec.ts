import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import {
  AppRole,
  DeletionRequestStatus,
  MeasurementUnit,
  OrderStatus,
  PaymentMethod,
  PaymentType,
  RoleStatus,
} from '@prisma/client';
import request from 'supertest';
import { CryptoService } from '../src/common/crypto/crypto.service';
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

describeE2E('Phase 3A E2E (orders, status history, payments, isolation & deletion)', () => {
  let app: INestApplication;
  let prisma: PrismaService;
  let crypto: CryptoService;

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
    crypto = app.get(CryptoService);

    await prisma.payment.deleteMany();
    await prisma.orderStatusHistory.deleteMany();
    await prisma.order.deleteMany();
    await prisma.measurement.deleteMany();
    await prisma.customer.deleteMany();
    await prisma.measurementTemplate.deleteMany({ where: { isSystem: false } });
    await prisma.auditLog.deleteMany();
    await prisma.dataDeletionRequest.deleteMany();
    await prisma.otpChallenge.deleteMany();
    await prisma.userRole.deleteMany();
    await prisma.user.deleteMany();

    const tA = await loginDevUser('+919511111111', [AppRole.HOME_TAILOR]);
    tailorAToken = tA.token;

    const tB = await loginDevUser('+919522222222', [AppRole.HOME_TAILOR]);
    tailorBToken = tB.token;

    const cU = await loginDevUser('+919533333333', [AppRole.CUSTOMER]);
    customerUserToken = cU.token;
    customerUserId = cU.userId;

    const adm = await loginDevUser('+919599999999', [AppRole.ADMIN]);
    adminToken = adm.token;
  }, 30000);

  afterAll(async () => {
    if (prisma) {
      await prisma.payment.deleteMany();
      await prisma.orderStatusHistory.deleteMany();
      await prisma.order.deleteMany();
      await prisma.measurement.deleteMany();
      await prisma.customer.deleteMany();
      await prisma.measurementTemplate.deleteMany({ where: { isSystem: false } });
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

  it('creates order with ₹800 price & ₹300 advance (₹500 balance), preserves measurement snapshot, flags late orders, and isolates other tailors', async () => {
    // 1) Tailor A creates customer & Shirt measurement v1 (chest = 40)
    const custRes = await request(app.getHttpServer())
      .post('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        name: 'Ramesh',
        phone: '+919544444444',
      })
      .expect(201);
    const customerId = custRes.body.id as string;

    const templatesRes = await request(app.getHttpServer())
      .get('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    const shirtTpl = templatesRes.body.find(
      (t: { garmentCode: string }) => t.garmentCode === 'shirt',
    );

    const m1 = await request(app.getHttpServer())
      .post(`/api/v1/customers/${customerId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtTpl.id,
        unitUsed: MeasurementUnit.in,
        values: { chest: 40, shoulder: 17, sleeve_length: 24, shirt_length: 29 },
      })
      .expect(201);

    // 2) Create order with past due date (yesterday), ₹800 (80000 paise) price, ₹300 (30000 paise) advance
    const yesterday = new Date();
    yesterday.setUTCDate(yesterday.getUTCDate() - 1);

    const orderRes = await request(app.getHttpServer())
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        customerId,
        measurementId: m1.body.id,
        garmentType: 'Shirt',
        quantity: 2,
        notes: 'Collar stiff',
        dueDate: yesterday.toISOString(),
        pricePaise: 80000,
        advancePaise: 30000,
        advanceMethod: PaymentMethod.CASH,
      })
      .expect(201);

    const orderId = orderRes.body.id as string;
    expect(orderRes.body.pricePaise).toBe(80000);
    expect(orderRes.body.paidPaise).toBe(30000);
    expect(orderRes.body.balancePaise).toBe(50000); // ₹500
    expect(orderRes.body.isLate).toBe(true);
    expect(orderRes.body.status).toBe(OrderStatus.RECEIVED);
    expect(orderRes.body.measurementSnapshot.values.chest).toBe(40);

    // Verify notes AND measurement snapshot are encrypted at rest
    const dbOrder = await prisma.order.findUniqueOrThrow({ where: { id: orderId } });
    expect(dbOrder.notesEncrypted?.startsWith('v1:')).toBe(true);
    expect(crypto.decrypt(dbOrder.notesEncrypted!)).toBe('Collar stiff');
    expect(dbOrder.measurementSnapshotEncrypted?.startsWith('v1:')).toBe(true);
    expect(dbOrder.measurementSnapshotEncrypted).not.toContain('chest');
    const decryptedSnapshot = JSON.parse(
      crypto.decrypt(dbOrder.measurementSnapshotEncrypted!),
    );
    expect(decryptedSnapshot.values.chest).toBe(40);

    // 3) Changing customer measurement (v2 chest = 42) does NOT alter old order snapshot
    await request(app.getHttpServer())
      .post(`/api/v1/customers/${customerId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtTpl.id,
        unitUsed: MeasurementUnit.in,
        values: { chest: 42, shoulder: 17, sleeve_length: 24, shirt_length: 29 },
      })
      .expect(201);

    const oldOrderAfter = await request(app.getHttpServer())
      .get(`/api/v1/orders/${orderId}`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(oldOrderAfter.body.measurementSnapshot.versionNumber).toBe(1);
    expect(oldOrderAfter.body.measurementSnapshot.values.chest).toBe(40);

    // 4) Status history & later payment
    await request(app.getHttpServer())
      .patch(`/api/v1/orders/${orderId}/status`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ status: OrderStatus.STITCHING, notes: 'Started stitching' })
      .expect(200);

    const paidRes = await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/payments`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        amountPaise: 50000,
        paymentType: PaymentType.BALANCE,
        method: PaymentMethod.UPI_MANUAL,
        notes: 'Final settlement',
      })
      .expect(201);

    expect(paidRes.body.paidPaise).toBe(80000);
    expect(paidRes.body.balancePaise).toBe(0);
    expect(paidRes.body.statusHistory).toHaveLength(2);
    expect(paidRes.body.payments).toHaveLength(2);

    // 5) Tailor home summary reflects real late order count
    const summaryRes = await request(app.getHttpServer())
      .get('/api/v1/orders/summary')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(summaryRes.body.lateCount).toBe(1);
    expect(summaryRes.body.pendingBalancePaise).toBe(0);

    // 6) Cross-tailor isolation: Tailor B cannot see or modify Tailor A's orders
    const bList = await request(app.getHttpServer())
      .get('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(200);
    expect(bList.body).toHaveLength(0);

    await request(app.getHttpServer())
      .get(`/api/v1/orders/${orderId}`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(403);

    await request(app.getHttpServer())
      .patch(`/api/v1/orders/${orderId}/status`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .send({ status: OrderStatus.CANCELLED })
      .expect(403);

    await request(app.getHttpServer())
      .post(`/api/v1/orders/${orderId}/payments`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .send({ amountPaise: 1000, paymentType: PaymentType.PARTIAL })
      .expect(403);
  });

  it('scrubs personal data from orders on customer data deletion without breaking payment ledger', async () => {
    const custRes = await request(app.getHttpServer())
      .post('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        name: 'Vikram',
        phone: '+919533333333',
        hasSmartphone: true,
      })
      .expect(201);

    const custId = custRes.body.id as string;
    await prisma.customer.update({
      where: { id: custId },
      data: { linkedUserId: customerUserId },
    });

    const orderRes = await request(app.getHttpServer())
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        customerId: custId,
        garmentType: 'Pant',
        notes: 'Sensitive note',
        dueDate: new Date().toISOString(),
        pricePaise: 60000,
        advancePaise: 20000,
      })
      .expect(201);

    const delReq = await request(app.getHttpServer())
      .post('/api/v1/users/me/deletion-request')
      .set('Authorization', `Bearer ${customerUserToken}`)
      .send({ reason: 'Erase my data' })
      .expect(201);

    await request(app.getHttpServer())
      .patch(`/api/v1/admin/deletion-requests/${delReq.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        status: DeletionRequestStatus.COMPLETED,
        resolutionNotes: 'Cleared linked customer & order PII',
      })
      .expect(200);

    const orderAfter = await prisma.order.findUniqueOrThrow({
      where: { id: orderRes.body.id },
    });
    expect(orderAfter.notesEncrypted).toBeNull();
    expect(orderAfter.measurementSnapshotEncrypted).toBeNull();
    expect(orderAfter.measurementId).toBeNull();
    expect(orderAfter.pricePaise).toBe(60000);
  });

  it('passes Test Kumar 6-step verification (balance, overpayment, full payment, old measurement, due today, cancelled order)', async () => {
    // Setup: Add "Test Kumar" & shirt measurement chest 40
    const custRes = await request(app.getHttpServer())
      .post('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ name: 'Test Kumar', phone: '+919566666666' })
      .expect(201);
    const kumarId = custRes.body.id as string;

    const tplRes = await request(app.getHttpServer())
      .get('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    const shirtTpl = tplRes.body.find(
      (t: { garmentCode: string }) => t.garmentCode === 'shirt',
    );

    const m1 = await request(app.getHttpServer())
      .post(`/api/v1/customers/${kumarId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtTpl.id,
        unitUsed: MeasurementUnit.in,
        values: { chest: 40, shoulder: 17, sleeve_length: 24, shirt_length: 29 },
      })
      .expect(201);

    // Test 1: balance (price 800, advance 300, due tomorrow -> balance 500)
    const now = new Date();
    const tomorrow = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1, 12));
    const order1 = await request(app.getHttpServer())
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        customerId: kumarId,
        measurementId: m1.body.id,
        garmentType: 'Shirt',
        dueDate: tomorrow.toISOString(),
        pricePaise: 80000,
        advancePaise: 30000,
      })
      .expect(201);
    const order1Id = order1.body.id as string;
    expect(order1.body.balancePaise).toBe(50000);

    // Test 2: overpayment (600 > 500 -> 400 error, balance stays 500)
    await request(app.getHttpServer())
      .post(`/api/v1/orders/${order1Id}/payments`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ amountPaise: 60000, paymentType: PaymentType.BALANCE })
      .expect(400);

    const afterOverpay = await request(app.getHttpServer())
      .get(`/api/v1/orders/${order1Id}`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(afterOverpay.body.balancePaise).toBe(50000);

    // Test 3: full payment (500 -> balance 0)
    const afterFull = await request(app.getHttpServer())
      .post(`/api/v1/orders/${order1Id}/payments`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ amountPaise: 50000, paymentType: PaymentType.BALANCE })
      .expect(201);
    expect(afterFull.body.balancePaise).toBe(0);

    // Test 4: old measurement stays (save chest 42 -> order1 still 40, history has 40 & 42)
    await request(app.getHttpServer())
      .post(`/api/v1/customers/${kumarId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtTpl.id,
        unitUsed: MeasurementUnit.in,
        values: { chest: 42, shoulder: 17, sleeve_length: 24, shirt_length: 29 },
      })
      .expect(201);

    const order1Check = await request(app.getHttpServer())
      .get(`/api/v1/orders/${order1Id}`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(order1Check.body.measurementSnapshot.values.chest).toBe(40);

    const hist = await request(app.getHttpServer())
      .get(`/api/v1/customers/${kumarId}/measurements/history?templateId=${shirtTpl.id}`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(hist.body.map((m: { values: { chest: number } }) => m.values.chest)).toEqual(
      expect.arrayContaining([40, 42]),
    );

    // Test 5: due today (₹400 today, no advance -> dueToday +1, late unchanged)
    const beforeSummary = await request(app.getHttpServer())
      .get('/api/v1/orders/summary')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);

    const todayNoon = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 12));
    const order2 = await request(app.getHttpServer())
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        customerId: kumarId,
        garmentType: 'Shirt',
        dueDate: todayNoon.toISOString(),
        pricePaise: 40000,
        advancePaise: 0,
      })
      .expect(201);
    const order2Id = order2.body.id as string;

    const afterTodaySummary = await request(app.getHttpServer())
      .get('/api/v1/orders/summary')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(afterTodaySummary.body.dueTodayCount).toBe(beforeSummary.body.dueTodayCount + 1);
    expect(afterTodaySummary.body.lateCount).toBe(beforeSummary.body.lateCount);
    expect(afterTodaySummary.body.pendingBalancePaise).toBe(
      beforeSummary.body.pendingBalancePaise + 40000,
    );

    // Test 6: cancelled order (cancel ₹400 order -> pendingBalance drops by ₹400)
    await request(app.getHttpServer())
      .patch(`/api/v1/orders/${order2Id}/status`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({ status: OrderStatus.CANCELLED })
      .expect(200);

    const afterCancelSummary = await request(app.getHttpServer())
      .get('/api/v1/orders/summary')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(afterCancelSummary.body.pendingBalancePaise).toBe(
      afterTodaySummary.body.pendingBalancePaise - 40000,
    );
  });
});
