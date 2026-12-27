import { BadRequestException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { MeasurementUnit } from '@prisma/client';
import { CryptoService } from '../common/crypto/crypto.service';
import { MeasurementsService } from './measurements.service';

describe('MeasurementsService', () => {
  const makeService = () => {
    const config = new ConfigService({
      DATA_ENCRYPTION_KEY: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      PHONE_HASH_SECRET: 'test-hmac-secret-at-least-32-chars-long',
    });
    const crypto = new CryptoService(config);
    const measurements: any[] = [];

    const prisma: any = {
      measurement: {
        findFirst: jest.fn().mockImplementation(async () => measurements[0] ?? null),
        create: jest.fn().mockImplementation(async ({ data }) => {
          const row = { id: `m-${measurements.length + 1}`, createdAt: new Date(), ...data };
          measurements.unshift(row);
          return row;
        }),
      },
      $transaction: jest.fn().mockImplementation(async (fn) => fn(prisma)),
    };

    const audit: any = { log: jest.fn() };
    const customersService: any = {
      assertOwnedCustomer: jest.fn().mockResolvedValue({
        id: 'cust-1',
        measurementRecheckMonths: 6,
      }),
    };
    const templatesService: any = {
      getAccessibleTemplate: jest.fn().mockResolvedValue({
        id: 'tpl-1',
        nameEn: 'Shirt',
        nameTa: 'சட்டை',
        garmentCode: 'shirt',
        fields: [
          { fieldKey: 'chest', labelEn: 'Chest', labelTa: 'மார்பு', sortOrder: 0 },
        ],
      }),
    };

    return {
      service: new MeasurementsService(
        prisma,
        crypto,
        audit,
        customersService,
        templatesService,
      ),
      measurements,
    };
  };

  it('converts values between inches and centimetres', () => {
    const { service } = makeService();
    const inCm = service.convertValues(
      { chest: 40 },
      MeasurementUnit.in,
      MeasurementUnit.cm,
    );
    expect(inCm.chest).toBe(101.6);

    const backToIn = service.convertValues(
      inCm,
      MeasurementUnit.cm,
      MeasurementUnit.in,
    );
    expect(backToIn.chest).toBe(40);
  });

  it('creates incrementing immutable versions with 6-month recheckDueAt and encrypted values', async () => {
    const { service, measurements } = makeService();
    const takenAt = '2026-01-01T00:00:00.000Z';

    const v1 = await service.createVersion('tailor-1', 'cust-1', {
      templateId: 'tpl-1',
      unitUsed: MeasurementUnit.in,
      values: { chest: 38.5 },
      notes: 'Loose fit',
      takenAt,
    });
    expect(v1.versionNumber).toBe(1);
    expect(v1.recheckDueAt.getUTCMonth()).toBe(6); // July (0-indexed 6)

    const v2 = await service.createVersion('tailor-1', 'cust-1', {
      templateId: 'tpl-1',
      unitUsed: MeasurementUnit.in,
      values: { chest: 39 },
      takenAt,
    });
    expect(v2.versionNumber).toBe(2);
    expect(measurements).toHaveLength(2);
    expect(measurements[0].valuesEncrypted.startsWith('v1:')).toBe(true);
  });

  it('rejects non-positive measurement values', async () => {
    const { service } = makeService();
    await expect(
      service.createVersion('tailor-1', 'cust-1', {
        templateId: 'tpl-1',
        unitUsed: MeasurementUnit.in,
        values: { chest: -5 },
      }),
    ).rejects.toThrow(BadRequestException);
  });
});
