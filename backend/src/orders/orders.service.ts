import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AuditAction,
  Order,
  OrderPhoto,
  OrderStatus,
  Payment,
  PaymentMethod,
  PaymentType,
  PhotoKind,
  Prisma,
} from '@prisma/client';
import { randomBytes, randomUUID } from 'crypto';
import { AuditService } from '../audit/audit.service';
import { CryptoService } from '../common/crypto/crypto.service';
import { SmsSenderService } from '../common/sms/sms-sender.service';
import { PhotoStorageService } from '../common/storage/photo-storage.service';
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

export interface UploadedPhotoFile {
  buffer: Buffer;
  mimetype: string;
  size: number;
  originalname: string;
}

const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;
const MAX_PHOTO_BYTES = 5 * 1024 * 1024; // 5 MB
const ALLOWED_PHOTO_MIMES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
]);

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly audit: AuditService,
    private readonly customersService: CustomersService,
    private readonly photoStorage: PhotoStorageService,
    private readonly smsSender: SmsSenderService,
  ) {}

  /** Computes net paid in whole paise (REFUND subtracts). */
  computePaidPaise(
    payments: Pick<Payment, 'amountPaise' | 'paymentType'>[],
  ): number {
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

  /** Start of day in India Standard Time (Asia/Kolkata, UTC+05:30). */
  startOfIstDay(date: Date): Date {
    const ist = new Date(date.getTime() + IST_OFFSET_MS);
    const utcMidnightForIstDate = Date.UTC(
      ist.getUTCFullYear(),
      ist.getUTCMonth(),
      ist.getUTCDate(),
    );
    return new Date(utcMidnightForIstDate - IST_OFFSET_MS);
  }

  /** End of day in India Standard Time (Asia/Kolkata, UTC+05:30). */
  endOfIstDay(date: Date): Date {
    return new Date(this.startOfIstDay(date).getTime() + 24 * 60 * 60 * 1000 - 1);
  }

  private isOrderOpen(status: OrderStatus): boolean {
    return status !== OrderStatus.DELIVERED && status !== OrderStatus.CANCELLED;
  }

  isOrderLate(order: Pick<Order, 'dueDate' | 'status'>, now = new Date()): boolean {
    if (!this.isOrderOpen(order.status)) return false;
    return order.dueDate < this.startOfIstDay(now);
  }

  isOrderDueToday(
    order: Pick<Order, 'dueDate' | 'status'>,
    now = new Date(),
  ): boolean {
    if (!this.isOrderOpen(order.status)) return false;
    return (
      order.dueDate >= this.startOfIstDay(now) &&
      order.dueDate <= this.endOfIstDay(now)
    );
  }

  private generateOrderNumber(): string {
    const ist = new Date(Date.now() + IST_OFFSET_MS);
    const y = ist.getUTCFullYear();
    const m = String(ist.getUTCMonth() + 1).padStart(2, '0');
    const d = String(ist.getUTCDate()).padStart(2, '0');
    const rand = randomBytes(2).toString('hex').toUpperCase();
    return `TS-${y}${m}${d}-${rand}`;
  }

  private toOrderResponse(
    order: Order & {
      customer: { id: string; name: string; phoneLast4: string };
      payments: Payment[];
      photos?: OrderPhoto[];
    },
    now = new Date(),
  ) {
    const paidPaise = this.computePaidPaise(order.payments);
    const balancePaise = this.computeBalancePaise(order.pricePaise, paidPaise);

    return {
      id: order.id,
      orderNumber: order.orderNumber,
      qrToken: order.qrToken,
      clientDraftId: order.clientDraftId,
      ownerTailorId: order.ownerTailorId,
      customerId: order.customerId,
      customerName: order.customer.name,
      phoneLast4: order.customer.phoneLast4,
      measurementId: order.measurementId,
      measurementSnapshot: order.measurementSnapshotEncrypted
        ? JSON.parse(this.crypto.decrypt(order.measurementSnapshotEncrypted))
        : null,
      garmentType: order.garmentType,
      quantity: order.quantity,
      notes: order.notesEncrypted
        ? this.crypto.decrypt(order.notesEncrypted)
        : null,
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
        customer: {
          select: { id: true, name: true, phoneLast4: true, phoneEncrypted: true },
        },
        payments: { orderBy: { paidAt: 'desc' } },
        statusHistory: { orderBy: { createdAt: 'desc' } },
        photos: { orderBy: { createdAt: 'desc' } },
        notifications: { orderBy: { createdAt: 'desc' } },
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
    // Idempotent offline draft retry: if (ownerTailorId, clientDraftId) exists, return it.
    if (dto.clientDraftId) {
      const existingDraftOrder = await this.prisma.order.findUnique({
        where: {
          ownerTailorId_clientDraftId: {
            ownerTailorId: tailorUserId,
            clientDraftId: dto.clientDraftId.trim(),
          },
        },
        include: {
          customer: { select: { id: true, name: true, phoneLast4: true } },
          payments: { orderBy: { paidAt: 'desc' } },
          statusHistory: { orderBy: { createdAt: 'desc' } },
          photos: { orderBy: { createdAt: 'desc' } },
          notifications: { orderBy: { createdAt: 'desc' } },
        },
      });
      if (existingDraftOrder) {
        return {
          ...this.toOrderResponse(existingDraftOrder),
          statusHistory: existingDraftOrder.statusHistory,
          payments: existingDraftOrder.payments,
          photos: existingDraftOrder.photos,
          notifications: existingDraftOrder.notifications,
        };
      }
    }

    await this.customersService.assertOwnedCustomer(tailorUserId, dto.customerId);

    const advancePaise = dto.advancePaise ?? 0;
    if (advancePaise > dto.pricePaise) {
      throw new BadRequestException('Advance cannot exceed order price.');
    }

    let measurementSnapshotEncrypted: string | null = null;
    if (dto.measurementId) {
      const measurement = await this.prisma.measurement.findUnique({
        where: { id: dto.measurementId },
      });
      if (!measurement || measurement.customerId !== dto.customerId) {
        throw new BadRequestException(
          'Selected measurement version does not belong to this customer.',
        );
      }
      measurementSnapshotEncrypted = this.crypto.encrypt(
        JSON.stringify({
          measurementId: measurement.id,
          templateId: measurement.templateId,
          versionNumber: measurement.versionNumber,
          unitUsed: measurement.unitUsed,
          values: JSON.parse(this.crypto.decrypt(measurement.valuesEncrypted)),
          templateSnapshot: measurement.templateSnapshot,
          takenAt: measurement.takenAt.toISOString(),
        }),
      );
    }

    const notesTrimmed = dto.notes?.trim();
    const notesEncrypted = notesTrimmed ? this.crypto.encrypt(notesTrimmed) : null;
    const dueDate = new Date(dto.dueDate);

    const created = await this.prisma.$transaction(async (tx) => {
      const order = await tx.order.create({
        data: {
          orderNumber: this.generateOrderNumber(),
          qrToken: randomUUID(),
          clientDraftId: dto.clientDraftId?.trim() || null,
          ownerTailorId: tailorUserId,
          customerId: dto.customerId,
          measurementId: dto.measurementId ?? null,
          measurementSnapshotEncrypted,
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
          photos: { orderBy: { createdAt: 'desc' } },
          notifications: { orderBy: { createdAt: 'desc' } },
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
      photos: created.photos,
      notifications: created.notifications,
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
      photos: order.photos,
      notifications: order.notifications,
    };
  }

  async getByQrToken(tailorUserId: string, qrToken: string) {
    const order = await this.prisma.order.findUnique({
      where: { qrToken: qrToken.trim() },
      select: { id: true, ownerTailorId: true },
    });
    if (!order) {
      throw new NotFoundException('Order QR tag not found.');
    }
    if (order.ownerTailorId !== tailorUserId) {
      throw new ForbiddenException('You do not have access to this order.');
    }
    return this.getById(tailorUserId, order.id);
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
        photos: existing.photos,
        notifications: existing.notifications,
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
          photos: { orderBy: { createdAt: 'desc' } },
          notifications: { orderBy: { createdAt: 'desc' } },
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
      photos: updated.photos,
      notifications: updated.notifications,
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

    if (dto.amountPaise <= 0) {
      throw new BadRequestException('Payment amount must be positive.');
    }

    if (dto.paymentType === PaymentType.REFUND) {
      if (currentPaid <= 0 || dto.amountPaise > currentPaid) {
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

  async uploadPhoto(
    tailorUserId: string,
    orderId: string,
    kind: PhotoKind,
    file: UploadedPhotoFile,
  ) {
    await this.assertOwnedOrder(tailorUserId, orderId);

    if (!file || !file.buffer || file.size <= 0) {
      throw new BadRequestException('A non-empty image file is required.');
    }
    const mime = file.mimetype.toLowerCase();
    if (!ALLOWED_PHOTO_MIMES.has(mime)) {
      throw new BadRequestException(
        'Only JPEG, PNG, and WebP images are allowed.',
      );
    }
    if (file.size > MAX_PHOTO_BYTES) {
      throw new BadRequestException('Image file size must not exceed 5 MB.');
    }

    const ext = mime === 'image/png' ? 'png' : mime === 'image/webp' ? 'webp' : 'jpg';
    const photoId = randomUUID();
    const storageKey = `orders/${orderId}/${photoId}.${ext}`;

    await this.photoStorage.save(storageKey, file.buffer);

    const created = await this.prisma.orderPhoto.create({
      data: {
        id: photoId,
        orderId,
        ownerTailorId: tailorUserId,
        kind,
        storageKey,
        mimeType: mime,
        sizeBytes: file.size,
      },
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.CREATE,
      entityType: 'order_photo',
      entityId: created.id,
      metadata: { orderId, kind, sizeBytes: file.size },
    });

    return created;
  }

  async getPhotoFile(tailorUserId: string, orderId: string, photoId: string) {
    const order = await this.assertOwnedOrder(tailorUserId, orderId);
    const photo = order.photos.find((p) => p.id === photoId);
    if (!photo) {
      throw new NotFoundException('Photo not found.');
    }

    const buffer = await this.photoStorage.read(photo.storageKey);
    return { photo, buffer };
  }

  async deletePhoto(tailorUserId: string, orderId: string, photoId: string) {
    const order = await this.assertOwnedOrder(tailorUserId, orderId);
    const photo = order.photos.find((p) => p.id === photoId);
    if (!photo) {
      throw new NotFoundException('Photo not found.');
    }

    await this.photoStorage.delete(photo.storageKey);
    await this.prisma.orderPhoto.delete({ where: { id: photoId } });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.DELETE,
      entityType: 'order_photo',
      entityId: photoId,
      metadata: { orderId },
    });

    return { deleted: true };
  }

  async sendReadyNotification(tailorUserId: string, orderId: string) {
    const order = await this.assertOwnedOrder(tailorUserId, orderId);
    if (order.status !== OrderStatus.READY) {
      throw new BadRequestException(
        'Ready-for-pickup notification can only be sent when order status is READY.',
      );
    }

    const phone =
      order.customer.phoneEncrypted === 'DELETED'
        ? null
        : this.crypto.decrypt(order.customer.phoneEncrypted);
    if (!phone) {
      throw new BadRequestException('Customer phone number is unavailable.');
    }

    const balancePaise = this.computeBalancePaise(
      order.pricePaise,
      this.computePaidPaise(order.payments),
    );
    const balanceRupees =
      balancePaise % 100 === 0
        ? `₹${Math.floor(balancePaise / 100)}`
        : `₹${(balancePaise / 100).toFixed(2)}`;
    const message =
      `ThaiyalSync: Your ${order.garmentType} order (${order.orderNumber}) is ready for pickup.` +
      (balancePaise > 0 ? ` Pending balance: ${balanceRupees}.` : '');

    await this.smsSender.sendReadyForPickup(phone, message);

    const log = await this.prisma.notificationLog.create({
      data: {
        orderId,
        ownerTailorId: tailorUserId,
        channel: 'SMS_MOCK',
        recipientLast4: order.customer.phoneLast4,
        message,
        status: 'MOCK_SENT',
      },
    });

    await this.audit.log({
      actorUserId: tailorUserId,
      action: AuditAction.CREATE,
      entityType: 'notification',
      entityId: log.id,
      metadata: { orderId, channel: 'SMS_MOCK' },
    });

    return log;
  }
}
