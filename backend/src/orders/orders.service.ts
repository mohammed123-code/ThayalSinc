import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AuditAction,
  Order,
  OrderStatus,
  Payment,
  PaymentMethod,
  PaymentType,
  Prisma,
} from '@prisma/client';
import { randomBytes } from 'crypto';
import { AuditService } from '../audit/audit.service';
import { CryptoService } from '../common/crypto/crypto.service';
import { CustomersService } from '../customers/customers.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateOrderDto,
  RecordPaymentDto,
  UpdateOrderStatusDto,
} from './dto/order.dto';

export interface OrderSummaryMetrics {
  dueTodayCount: number;
  lateCount: number;
  pendingBalancePaise: number;
  activeOrderCount: number;
}

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly audit: AuditService,
    private readonly customersService: CustomersService,
  ) {}

  /** Computes net paid in whole paise (REFUND subtracts). */
  computePaidPaise(payments: Pick<Payment, 'amountPaise' | 'paymentType'>[]): number {
    let total = 0;
    for (const p of payments) {
      if (p.paymentType === PaymentType.REFUND) {
        total -= p.amountPaise;
      } else {
        total += p.amountPaise;
      }
    }
    return total;
  }

  computeBalancePaise(pricePaise: number, paidPaise: number): number {
    return Math.max(0, pricePaise - paidPaise);
  }

  private startOfUtcDay(date: Date): Date {
    return new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
  }

  private endOfUtcDay(date: Date): Date {
    return new Date(
      Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate(), 23, 59, 59, 999),
    );
  }

  private isOrderOpen(status: OrderStatus): boolean {
    return status !== OrderStatus.DELIVERED && status !== OrderStatus.CANCELLED;
  }

  private isOrderLate(order: Pick<Order, 'dueDate' | 'status'>, now = new Date()): boolean {
    if (!this.isOrderOpen(order.status)) return false;
    return order.dueDate < this.startOfUtcDay(now);
  }

  private isOrderDueToday(order: Pick<Order, 'dueDate' | 'status'>, now = new Date()): boolean {
    if (!this.isOrderOpen(order.status)) return false;
    return order.dueDate >= this.startOfUtcDay(now) && order.dueDate <= this.endOfUtcDay(now);
  }

  private generateOrderNumber(): string {
    const now = new Date();
    const y = now.getUTCFullYear();
    const m = String(now.getUTCMonth() + 1).padStart(2, '0');
    const d = String(now.getUTCDate()).padStart(2, '0');
    const rand = randomBytes(2).toString('hex').toUpperCase();
    return `TS-${y}${m}${d}-${rand}`;
  }

  private toOrderResponse(
    order: Order & {
      customer: { id: string; name: string; phoneLast4: string };
      payments: Payment[];
    },
    now = new Date(),
  ) {
    const paidPaise = this.computePaidPaise(order.payments);
    const balancePaise = this.computeBalancePaise(order.pricePaise, paidPaise);

    return {
      id: order.id,
      orderNumber: order.orderNumber,
      ownerTailorId: order.ownerTailorId,
      customerId: order.customerId,
      customerName: order.customer.name,
      phoneLast4: order.customer.phoneLast4,
      measurementId: order.measurementId,
      measurementSnapshot: order.measurementSnapshot,
      garmentType: order.garmentType,
      quantity: order.quantity,
      notes: order.notesEncrypted ? this.crypto.decrypt(order.notesEncrypted) : null,
      dueDate: order.dueDate,
      pricePaise: order.pricePaise,
      paidPaise,
      balancePaise,
      status: order.status,
      isLate: this.isOrderLate(order, now),
      isDueToday: this.isOrderDueToday(order, now),
      deliveredAt: order.deliveredAt,
      cancelledAt: order.cancelledAt,
      createdAt: order.createdAt,
      updatedAt: order.updatedAt,
    };
  }

  private async assertOwnedOrder(tailorUserId: string, orderId: string) {
    const order = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: {
        customer: { select: { id: true, name: true, phoneLast4: true } },
        payments: { orderBy: { paidAt: 'desc' } },
        statusHistory: { orderBy: { createdAt: 'desc' } },
      },
    });
    if (!order) {
      throw new NotFoundException('Order not found.');
    }
    if (order.ownerTailorId !== tailorUserId) {
      throw new ForbiddenException('You do not have access to this order.');
    }
    return order;
  }

  async create(tailorUserId: string, dto: CreateOrderDto) {
    await this.customersService.assertOwnedCustomer(tailorUserId, dto.customerId);

    const advancePaise = dto.advancePaise ?? 0;
    if (advancePaise > dto.pricePaise) {
      throw new BadRequestException('Advance cannot exceed order price.');
    }

    let measurementSnapshot: Prisma.InputJsonValue | typeof Prisma.JsonNull =
      Prisma.JsonNull;
    if (dto.measurementId) {
      const measurement = await this.prisma.measurement.findUnique({
        where: { id: dto.measurementId },
      });
      if (!measurement || measurement.customerId !== dto.customerId) {
        throw new BadRequestException(
          'Selected measurement version does not belong to this customer.',
        );
      }
      measurementSnapshot = {
        measurementId: measurement.id,
        templateId: measurement.templateId,
        versionNumber: measurement.versionNumber,
        unitUsed: measurement.unitUsed,
        values: JSON.parse(this.crypto.decrypt(measurement.valuesEncrypted)),
        templateSnapshot: measurement.templateSnapshot,
        takenAt: measurement.takenAt.toISOString(),
      };
    }

    const notesTrimmed = dto.notes?.trim();
    const notesEncrypted = notesTrimmed ? this.crypto.encrypt(notesTrimmed) : null;
    const dueDate = new Date(dto.dueDate);

    const created = await this.prisma.$transaction(async (tx) => {
      const order = await tx.order.create({
        data: {
          orderNumber: this.generateOrderNumber(),
          ownerTailorId: tailorUserId,
          customerId: dto.customerId,
          measurementId: dto.measurementId ?? null,
          measurementSnapshot,
          garmentType: dto.garmentType.trim(),
          quantity: dto.quantity ?? 1,
          notesEncrypted,
          dueDate,
          pricePaise: dto.pricePaise,
          status: OrderStatus.RECEIVED,
          statusHistory: {
            create: {
              fromStatus: null,
              toStatus: OrderStatus.RECEIVED,
              changedById: tailorUserId,
              notes: 'Order received',
            },
          },
          ...(advancePaise > 0
            ? {
                payments: {
                  create: {
                    ownerTailorId: tailorUserId,
                    amountPaise: advancePaise,
                    paymentType: PaymentType.ADVANCE,
                    method: dto.advanceMethod ?? PaymentMethod.CASH,
                    notes: 'Advance payment at order creation',
                    recordedById: tailorUserId,
                  },
                },
              }
            : {}),
        },
        include: {
          customer: { select: { id: true, name: true, phoneLast4: true } },
          payments: { orderBy: { paidAt: 'desc' } },
          statusHistory: { orderBy: { createdAt: 'desc' } },
        },
      });

      await tx.auditLog.create({
        data: {
          actorUserId: tailorUserId,
          action: AuditAction.CREATE,
          entityType: 'order',
          entityId: order.id,
          metadata: {
            orderNumber: order.orderNumber,
            pricePaise: order.pricePaise,
            advancePaise,
          },
        },
      });

      return order;
    });

    return {
      ...this.toOrderResponse(created),
      statusHistory: created.statusHistory,
      payments: created.payments,
    };
  }

  async list(
    tailorUserId: string,
    filters: { status?: OrderStatus; search?: string; dueFilter?: string } = {},
  ) {
    const now = new Date();
    const trimmed = filters.search?.trim();

    const rows = await this.prisma.order.findMany({
      where: {
        ownerTailorId: tailorUserId,
        ...(filters.status ? { status: filters.status } : {}),
        ...(trimmed
          ? {
              OR: [
                { orderNumber: { contains: trimmed, mode: 'insensitive' } },
                { garmentType: { contains: trimmed, mode: 'insensitive' } },
                { customer: { name: { contains: trimmed, mode: 'insensitive' } } },
              ],
            }
          : {}),
      },
      include: {
        customer: { select: { id: true, name: true, phoneLast4: true } },
        payments: true,
      },
      orderBy: [{ dueDate: 'asc' }, { createdAt: 'desc' }],
    });

    let mapped = rows.map((r) => this.toOrderResponse(r, now));
    if (filters.dueFilter === 'late') {
      mapped = mapped.filter((o) => o.isLate);
    } else if (filters.dueFilter === 'today') {
      mapped = mapped.filter((o) => o.isDueToday);
    }
    return mapped;
  }

  async getSummary(tailorUserId: string): Promise<OrderSummaryMetrics> {
    const now = new Date();
    const rows = await this.prisma.order.findMany({
      where: {
        ownerTailorId: tailorUserId,
        status: { notIn: [OrderStatus.DELIVERED, OrderStatus.CANCELLED] },
      },
      include: { payments: true },
    });

    let dueTodayCount = 0;
    let lateCount = 0;
    let pendingBalancePaise = 0;

    for (const order of rows) {
      if (this.isOrderDueToday(order, now)) dueTodayCount++;
      if (this.isOrderLate(order, now)) lateCount++;
      const paid = this.computePaidPaise(order.payments);
      pendingBalancePaise += this.computeBalancePaise(order.pricePaise, paid);
    }

    return {
      dueTodayCount,
      lateCount,
      pendingBalancePaise,
      activeOrderCount: rows.length,
    };
  }

  async getById(tailorUserId: string, orderId: string) {
    const order = await this.assertOwnedOrder(tailorUserId, orderId);

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.VIEW,
      entityType: 'order',
      entityId: order.id,
    });

    return {
      ...this.toOrderResponse(order),
      statusHistory: order.statusHistory,
      payments: order.payments,
    };
  }

  async updateStatus(
    tailorUserId: string,
    orderId: string,
    dto: UpdateOrderStatusDto,
  ) {
    const existing = await this.assertOwnedOrder(tailorUserId, orderId);
    if (existing.status === dto.status) {
      return {
        ...this.toOrderResponse(existing),
        statusHistory: existing.statusHistory,
        payments: existing.payments,
      };
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      await tx.orderStatusHistory.create({
        data: {
          orderId,
          fromStatus: existing.status,
          toStatus: dto.status,
          changedById: tailorUserId,
          notes: dto.notes?.trim() || null,
        },
      });

      const order = await tx.order.update({
        where: { id: orderId },
        data: {
          status: dto.status,
          ...(dto.status === OrderStatus.DELIVERED ? { deliveredAt: new Date() } : {}),
          ...(dto.status === OrderStatus.CANCELLED ? { cancelledAt: new Date() } : {}),
        },
        include: {
          customer: { select: { id: true, name: true, phoneLast4: true } },
          payments: { orderBy: { paidAt: 'desc' } },
          statusHistory: { orderBy: { createdAt: 'desc' } },
        },
      });

      await tx.auditLog.create({
        data: {
          actorUserId: tailorUserId,
          action: AuditAction.UPDATE,
          entityType: 'order_status',
          entityId: orderId,
          metadata: { fromStatus: existing.status, toStatus: dto.status },
        },
      });

      return order;
    });

    return {
      ...this.toOrderResponse(updated),
      statusHistory: updated.statusHistory,
      payments: updated.payments,
    };
  }

  async recordPayment(
    tailorUserId: string,
    orderId: string,
    dto: RecordPaymentDto,
  ) {
    const existing = await this.assertOwnedOrder(tailorUserId, orderId);
    const currentPaid = this.computePaidPaise(existing.payments);
    const remaining = this.computeBalancePaise(existing.pricePaise, currentPaid);

    if (dto.paymentType === PaymentType.REFUND) {
      if (dto.amountPaise > currentPaid) {
        throw new BadRequestException('Refund cannot exceed total paid amount.');
      }
    } else if (dto.amountPaise > remaining) {
      throw new BadRequestException(
        'Payment amount cannot exceed the remaining balance.',
      );
    }

    await this.prisma.$transaction(async (tx) => {
      const payment = await tx.payment.create({
        data: {
          orderId,
          ownerTailorId: tailorUserId,
          amountPaise: dto.amountPaise,
          paymentType: dto.paymentType,
          method: dto.method ?? PaymentMethod.CASH,
          notes: dto.notes?.trim() || null,
          recordedById: tailorUserId,
          paidAt: dto.paidAt ? new Date(dto.paidAt) : new Date(),
        },
      });

      await tx.auditLog.create({
        data: {
          actorUserId: tailorUserId,
          action: AuditAction.CREATE,
          entityType: 'payment',
          entityId: payment.id,
          metadata: {
            orderId,
            amountPaise: payment.amountPaise,
            paymentType: payment.paymentType,
          },
        },
      });
    });

    return this.getById(tailorUserId, orderId);
  }
}
