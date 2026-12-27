import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import {
  AppRole,
  DeletionRequestStatus,
  MeasurementUnit,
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

describeE2E('Phase 2A E2E (customers, templates, measurements, isolation & deletion)', () => {
  let app: INestApplication;
  let prisma: PrismaService;
  let crypto: CryptoService;

  let tailorAToken: string;
  let tailorAId: string;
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
    process.env.OTP_MAX_SENDS_PER_HOUR = '10';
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

    await prisma.measurement.deleteMany();
    await prisma.customer.deleteMany();
    await prisma.measurementTemplate.deleteMany({ where: { isSystem: false } });
    await prisma.auditLog.deleteMany();
    await prisma.dataDeletionRequest.deleteMany();
    await prisma.otpChallenge.deleteMany();
    await prisma.userRole.deleteMany();
    await prisma.user.deleteMany();

    const tA = await loginDevUser('+919111111111', [AppRole.HOME_TAILOR]);
    tailorAToken = tA.token;
    tailorAId = tA.userId;

    const tB = await loginDevUser('+919222222222', [AppRole.HOME_TAILOR]);
    tailorBToken = tB.token;

    const cU = await loginDevUser('+919333333333', [AppRole.CUSTOMER]);
    customerUserToken = cU.token;
    customerUserId = cU.userId;

    const adm = await loginDevUser('+919999999999', [AppRole.ADMIN]);
    adminToken = adm.token;
  }, 30000);

  afterAll(async () => {
    if (prisma) {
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

  it('seeds system templates (shirt, pant, blouse, churidar) and supports safe custom template edits', async () => {
    const listRes = await request(app.getHttpServer())
      .get('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);

    const codes = listRes.body.map((t: { garmentCode: string }) => t.garmentCode);
    expect(codes).toEqual(
      expect.arrayContaining(['shirt', 'pant', 'blouse', 'churidar']),
    );

    // Tailor A creates a custom template
    const customRes = await request(app.getHttpServer())
      .post('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        nameEn: 'Kurta',
        nameTa: 'குர்தா',
        fields: [
          { fieldKey: 'chest', labelEn: 'Chest', labelTa: 'மார்பு', isRequired: true },
          { fieldKey: 'sleeve', labelEn: 'Sleeve', labelTa: 'கை' },
        ],
      })
      .expect(201);

    // Tailor B cannot edit Tailor A's custom template
    await request(app.getHttpServer())
      .patch(`/api/v1/templates/${customRes.body.id}`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .send({ nameEn: 'Hijacked' })
      .expect(403);
  });

  it('creates encrypted customers & family profiles, enforces cross-tailor isolation, and versions measurements', async () => {
    // 1) Tailor A creates primary customer + family member sharing one phone number
    const custRes = await request(app.getHttpServer())
      .post('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        name: 'Kavitha',
        phone: '+919444444444',
        notes: 'Prefers cotton lining',
        hasSmartphone: false,
      })
      .expect(201);

    const primaryId = custRes.body.id as string;
    expect(custRes.body.phone).toBe('+919444444444');
    expect(custRes.body.measurementRecheckMonths).toBe(6);

    // Verify encrypted at rest in DB
    const dbCust = await prisma.customer.findUniqueOrThrow({
      where: { id: primaryId },
    });
    expect(dbCust.phoneEncrypted.startsWith('v1:')).toBe(true);
    expect(dbCust.phoneEncrypted).not.toContain('9444444444');
    expect(dbCust.notesEncrypted?.startsWith('v1:')).toBe(true);
    expect(crypto.decrypt(dbCust.phoneEncrypted)).toBe('+919444444444');

    const famRes = await request(app.getHttpServer())
      .post(`/api/v1/customers/${primaryId}/family`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        name: 'Divya',
        relationship: 'Daughter',
      })
      .expect(201);

    expect(famRes.body.familyGroupId).toBe(custRes.body.familyGroupId);
    expect(famRes.body.phone).toBe('+919444444444');

    // Search by name AND by phone number
    const nameSearch = await request(app.getHttpServer())
      .get('/api/v1/customers/search?q=Kavitha')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(nameSearch.body).toHaveLength(1);
    expect(nameSearch.body[0].name).toBe('Kavitha');

    // 2) Search by exact phone (via blind index) returns both family members for Tailor A
    const phoneSearch = await request(app.getHttpServer())
      .get('/api/v1/customers/search?q=9444444444')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(phoneSearch.body).toHaveLength(2);

    // 3) Cross-tailor isolation: Tailor B sees 0 results and gets 403 on every direct access
    const tailorBList = await request(app.getHttpServer())
      .get('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(200);
    expect(tailorBList.body).toHaveLength(0);

    const tailorBSearch = await request(app.getHttpServer())
      .get('/api/v1/customers/search?q=9444444444')
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(200);
    expect(tailorBSearch.body).toHaveLength(0);

    await request(app.getHttpServer())
      .get(`/api/v1/customers/${primaryId}`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(403);

    await request(app.getHttpServer())
      .patch(`/api/v1/customers/${primaryId}`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .send({ name: 'Hacked' })
      .expect(403);

    await request(app.getHttpServer())
      .delete(`/api/v1/customers/${primaryId}`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(403);

    // Customer-only account cannot call tailor customer routes
    await request(app.getHttpServer())
      .get('/api/v1/customers')
      .set('Authorization', `Bearer ${customerUserToken}`)
      .expect(403);

    // 4) Create custom template, record v1 (8 months ago -> recheck due!), edit template, record v2
    const tplRes = await request(app.getHttpServer())
      .post('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        nameEn: 'Pavadai',
        nameTa: 'பாவாடை',
        fields: [
          { fieldKey: 'waist', labelEn: 'Waist', labelTa: 'இடுப்பு' },
          { fieldKey: 'old_field', labelEn: 'Old Field', labelTa: 'பழைய அளவு' },
        ],
      })
      .expect(201);

    const eightMonthsAgo = new Date();
    eightMonthsAgo.setMonth(eightMonthsAgo.getMonth() - 8);

    const m1 = await request(app.getHttpServer())
      .post(`/api/v1/customers/${primaryId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: tplRes.body.id,
        unitUsed: MeasurementUnit.in,
        values: { waist: 28, old_field: 36 },
        notes: 'Festival order',
        takenAt: eightMonthsAgo.toISOString(),
      })
      .expect(201);

    expect(m1.body.versionNumber).toBe(1);
    expect(m1.body.isRecheckDue).toBe(true);

    // Recheck due endpoint flags Kavitha
    const dueRes = await request(app.getHttpServer())
      .get('/api/v1/measurements/recheck-due')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(dueRes.body.some((d: { customerId: string }) => d.customerId === primaryId)).toBe(
      true,
    );

    // Edit template to remove 'old_field' -> v1 snapshot still preserves it!
    await request(app.getHttpServer())
      .patch(`/api/v1/templates/${tplRes.body.id}`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        fields: [{ fieldKey: 'waist', labelEn: 'Waist', labelTa: 'இடுப்பு' }],
      })
      .expect(200);

    const m2 = await request(app.getHttpServer())
      .post(`/api/v1/customers/${primaryId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: tplRes.body.id,
        unitUsed: MeasurementUnit.in,
        values: { waist: 29 },
      })
      .expect(201);
    expect(m2.body.versionNumber).toBe(2);
    expect(m2.body.isRecheckDue).toBe(false);

    // History returns both versions in cm conversion cleanly, with v1 keeping old_field snapshot
    const histRes = await request(app.getHttpServer())
      .get(`/api/v1/customers/${primaryId}/measurements/history?templateId=${tplRes.body.id}&unit=cm`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    expect(histRes.body).toHaveLength(2);
    expect(histRes.body[0].versionNumber).toBe(2);
    expect(histRes.body[1].versionNumber).toBe(1);
    expect(histRes.body[1].values.old_field).toBe(91.44); // 36 in * 2.54

    // Tailor B cannot view or create measurements for Tailor A's customer
    await request(app.getHttpServer())
      .get(`/api/v1/customers/${primaryId}/measurements`)
      .set('Authorization', `Bearer ${tailorBToken}`)
      .expect(403);

    // 5) Save a Shirt measurement, change it, confirm both versions remain & convert in <-> cm
    const allTemplates = await request(app.getHttpServer())
      .get('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    const shirtTpl = allTemplates.body.find(
      (t: { garmentCode: string }) => t.garmentCode === 'shirt',
    );
    expect(shirtTpl).toBeTruthy();

    await request(app.getHttpServer())
      .post(`/api/v1/customers/${primaryId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtTpl.id,
        unitUsed: MeasurementUnit.in,
        values: { chest: 40, shoulder: 17, sleeve_length: 24, shirt_length: 29 },
      })
      .expect(201);

    await request(app.getHttpServer())
      .post(`/api/v1/customers/${primaryId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtTpl.id,
        unitUsed: MeasurementUnit.in,
        values: { chest: 41, shoulder: 17, sleeve_length: 24, shirt_length: 29 },
      })
      .expect(201);

    const shirtHistCm = await request(app.getHttpServer())
      .get(
        `/api/v1/customers/${primaryId}/measurements/history?templateId=${shirtTpl.id}&unit=cm`,
      )
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);

    expect(shirtHistCm.body).toHaveLength(2);
    expect(shirtHistCm.body[0].versionNumber).toBe(2);
    expect(shirtHistCm.body[0].values.chest).toBe(104.14); // 41 in * 2.54
    expect(shirtHistCm.body[1].versionNumber).toBe(1);
    expect(shirtHistCm.body[1].values.chest).toBe(101.6); // 40 in * 2.54
  });

  it('deletes linked customer records & measurements on deletion completion without erasing family members', async () => {
    // Tailor A creates a customer linked to customerUserId + a family member on the same phone
    const linkedPhone = '+919333333333';
    const primaryRes = await request(app.getHttpServer())
      .post('/api/v1/customers')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        name: 'Suresh',
        phone: linkedPhone,
        notes: 'Private customer note',
        hasSmartphone: true,
      })
      .expect(201);

    const linkedCustId = primaryRes.body.id as string;
    await prisma.customer.update({
      where: { id: linkedCustId },
      data: { linkedUserId: customerUserId },
    });

    const familyRes = await request(app.getHttpServer())
      .post(`/api/v1/customers/${linkedCustId}/family`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        name: 'Lakshmi',
        relationship: 'Spouse',
      })
      .expect(201);
    const familyCustId = familyRes.body.id as string;

    // Fetch a system template & create a measurement for both Suresh and Lakshmi
    const templates = await request(app.getHttpServer())
      .get('/api/v1/templates')
      .set('Authorization', `Bearer ${tailorAToken}`)
      .expect(200);
    const shirtId = templates.body[0].id as string;

    await request(app.getHttpServer())
      .post(`/api/v1/customers/${linkedCustId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtId,
        unitUsed: MeasurementUnit.in,
        values: { chest: 40 },
      })
      .expect(201);

    await request(app.getHttpServer())
      .post(`/api/v1/customers/${familyCustId}/measurements`)
      .set('Authorization', `Bearer ${tailorAToken}`)
      .send({
        templateId: shirtId,
        unitUsed: MeasurementUnit.in,
        values: { chest: 36 },
      })
      .expect(201);

    // Customer submits deletion request
    const delReq = await request(app.getHttpServer())
      .post('/api/v1/users/me/deletion-request')
      .set('Authorization', `Bearer ${customerUserToken}`)
      .send({ reason: 'Delete my data', includesUnlinkedRecords: false })
      .expect(201);

    await request(app.getHttpServer())
      .patch(`/api/v1/admin/deletion-requests/${delReq.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        status: DeletionRequestStatus.COMPLETED,
        resolutionNotes: 'Completed linked record erasure',
      })
      .expect(200);

    // Suresh's linked customer record & measurements are erased/anonymised
    const sureshAfter = await prisma.customer.findUniqueOrThrow({
      where: { id: linkedCustId },
    });
    expect(sureshAfter.name).toBe('Deleted Customer');
    expect(sureshAfter.phoneEncrypted).toBe('DELETED');
    expect(sureshAfter.notesEncrypted).toBeNull();
    expect(sureshAfter.linkedUserId).toBeNull();
    expect(sureshAfter.isArchived).toBe(true);

    const sureshMeasurements = await prisma.measurement.findMany({
      where: { customerId: linkedCustId },
    });
    expect(sureshMeasurements).toHaveLength(0);

    // Lakshmi (family member sharing the same phone) is COMPLETELY PRESERVED!
    const lakshmiAfter = await prisma.customer.findUniqueOrThrow({
      where: { id: familyCustId },
    });
    expect(lakshmiAfter.name).toBe('Lakshmi');
    expect(lakshmiAfter.isArchived).toBe(false);
    expect(crypto.decrypt(lakshmiAfter.phoneEncrypted)).toBe(linkedPhone);

    const lakshmiMeasurements = await prisma.measurement.findMany({
      where: { customerId: familyCustId },
    });
    expect(lakshmiMeasurements).toHaveLength(1);
  });
});
