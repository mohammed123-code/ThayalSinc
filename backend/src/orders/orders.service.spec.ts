import { BadRequestException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PaymentType } from '@prisma/client';
import { CryptoService } from '../common/crypto/crypto.service';
import { OrdersService } from './orders.service';

describe('OrdersService', () => {
  const makeService = () => {
    const config = new ConfigService({
      DATA_ENCRYPTION_KEY:
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      PHONE_HASH_SECRET: 'test-hmac-secret-at-least-32-chars-long',
    });
    const crypto = new CryptoService(config);
    const prisma: any = {
      order: {
        findUnique: jest.fn(),
        findMany: jest.fn(),
        create: jest.fn(),
        update: jest.fn(),
      },
      measurement: {
        findUnique: jest.fn(),
      },
      $transaction: jest.fn().mockImplementation(async (fn) => fn(prisma)),
    };
    const audit: any = { log: jest.fn() };
    const customersService: any = {
      assertOwnedCustomer: jest.fn().mockResolvedValue({ id: 'cust-1' }),
    };

    return {
      service: new OrdersService(prisma, crypto, audit, customersService),
      prisma,
    };
  };

  it('computes balance in whole paise accurately (₹800 price - ₹300 advance = ₹500)', () => {
    const { service } = makeService();
    const paid = service.computePaidPaise([
      { amountPaise: 30000, paymentType: PaymentType.ADVANCE },
    ]);
    expect(paid).toBe(30000);
    expect(service.computeBalancePaise(80000, paid)).toBe(50000);

    const afterPartial = service.computePaidPaise([
      { amountPaise: 30000, paymentType: PaymentType.ADVANCE },
      { amountPaise: 20000, paymentType: PaymentType.PARTIAL },
    ]);
    expect(afterPartial).toBe(50000);
    expect(service.computeBalancePaise(80000, afterPartial)).toBe(30000);

    const afterRefund = service.computePaidPaise([
      { amountPaise: 30000, paymentType: PaymentType.ADVANCE },
      { amountPaise: 10000, paymentType: PaymentType.REFUND },
    ]);
    expect(afterRefund).toBe(20000);
    expect(service.computeBalancePaise(80000, afterRefund)).toBe(60000);
  });

  it('rejects advance greater than order price', async () => {
    const { service } = makeService();
    await expect(
      service.create('tailor-1', {
        customerId: 'cust-1',
        garmentType: 'Shirt',
        dueDate: new Date().toISOString(),
        pricePaise: 80000,
        advancePaise: 90000,
      }),
    ).rejects.toThrow(BadRequestException);
  });
});
