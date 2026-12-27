import { BadRequestException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { OrderStatus, PaymentType } from '@prisma/client';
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
    const photoStorage: any = {
      save: jest.fn(),
      read: jest.fn(),
      delete: jest.fn(),
    };
    const smsSender: any = {
      sendReadyForPickup: jest.fn().mockResolvedValue({ mode: 'mock', accepted: true }),
    };

    return {
      service: new OrdersService(
        prisma,
        crypto,
        audit,
        customersService,
        photoStorage,
        smsSender,
      ),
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

  it('uses India Standard Time (Asia/Kolkata, UTC+05:30) for dueToday and late checks', () => {
    const { service } = makeService();

    // 2026-12-27T20:00:00Z is 2026-12-28 01:30:00 IST (already Dec 28 in India!)
    const nowIstDec28 = new Date('2026-12-27T20:00:00.000Z');
    const dueDec27 = new Date('2026-12-27T12:00:00.000Z');
    const dueDec28 = new Date('2026-12-28T12:00:00.000Z');

    expect(
      service.isOrderLate(
        { dueDate: dueDec27, status: OrderStatus.RECEIVED },
        nowIstDec28,
      ),
    ).toBe(true);
    expect(
      service.isOrderDueToday(
        { dueDate: dueDec27, status: OrderStatus.RECEIVED },
        nowIstDec28,
      ),
    ).toBe(false);
    expect(
      service.isOrderDueToday(
        { dueDate: dueDec28, status: OrderStatus.RECEIVED },
        nowIstDec28,
      ),
    ).toBe(true);

    // 2026-12-27T18:20:00Z is 2026-12-27 23:50:00 IST (still Dec 27 in India!)
    const nowIstDec27Night = new Date('2026-12-27T18:20:00.000Z');
    expect(
      service.isOrderDueToday(
        { dueDate: dueDec27, status: OrderStatus.RECEIVED },
        nowIstDec27Night,
      ),
    ).toBe(true);
    expect(
      service.isOrderLate(
        { dueDate: dueDec27, status: OrderStatus.RECEIVED },
        nowIstDec27Night,
      ),
    ).toBe(false);
  });

  it('blocks invalid refunds (zero paid, refund > paid, or non-positive amount)', async () => {
    const { service, prisma } = makeService();
    prisma.order.findUnique.mockResolvedValue({
      id: 'order-1',
      ownerTailorId: 'tailor-1',
      pricePaise: 80000,
      customer: { id: 'cust-1', name: 'A', phoneLast4: '1111' },
      payments: [{ amountPaise: 30000, paymentType: PaymentType.ADVANCE }],
      statusHistory: [],
      photos: [],
      notifications: [],
    });

    await expect(
      service.recordPayment('tailor-1', 'order-1', {
        amountPaise: 40000,
        paymentType: PaymentType.REFUND,
      }),
    ).rejects.toThrow(BadRequestException);

    await expect(
      service.recordPayment('tailor-1', 'order-1', {
        amountPaise: 0,
        paymentType: PaymentType.REFUND,
      }),
    ).rejects.toThrow(BadRequestException);

    // When 0 paid, any refund is blocked
    prisma.order.findUnique.mockResolvedValue({
      id: 'order-2',
      ownerTailorId: 'tailor-1',
      pricePaise: 80000,
      customer: { id: 'cust-1', name: 'A', phoneLast4: '1111' },
      payments: [],
      statusHistory: [],
      photos: [],
      notifications: [],
    });

    await expect(
      service.recordPayment('tailor-1', 'order-2', {
        amountPaise: 1000,
        paymentType: PaymentType.REFUND,
      }),
    ).rejects.toThrow(BadRequestException);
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
