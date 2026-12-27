String formatRupees(int paise) {
  final whole = paise ~/ 100;
  final rem = (paise % 100).abs();
  if (rem == 0) {
    return '₹$whole';
  }
  return '₹$whole.${rem.toString().padLeft(2, '0')}';
}

enum OrderStatus {
  received('RECEIVED'),
  cutting('CUTTING'),
  stitching('STITCHING'),
  ready('READY'),
  delivered('DELIVERED'),
  cancelled('CANCELLED');

  const OrderStatus(this.apiValue);
  final String apiValue;

  static OrderStatus fromApi(String val) {
    return OrderStatus.values.firstWhere(
      (s) => s.apiValue == val,
      orElse: () => OrderStatus.received,
    );
  }

  String label(bool isTa) {
    if (!isTa) {
      return switch (this) {
        OrderStatus.received => 'Received',
        OrderStatus.cutting => 'Cutting',
        OrderStatus.stitching => 'Stitching',
        OrderStatus.ready => 'Ready',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.cancelled => 'Cancelled',
      };
    }
    return switch (this) {
      OrderStatus.received => 'பெறப்பட்டது',
      OrderStatus.cutting => 'வெட்டுதல்',
      OrderStatus.stitching => 'தையல்',
      OrderStatus.ready => 'தயார்',
      OrderStatus.delivered => 'வழங்கப்பட்டது',
      OrderStatus.cancelled => 'ரத்து',
    };
  }
}

enum PaymentType {
  advance('ADVANCE'),
  partial('PARTIAL'),
  balance('BALANCE'),
  refund('REFUND');

  const PaymentType(this.apiValue);
  final String apiValue;

  static PaymentType fromApi(String val) {
    return PaymentType.values.firstWhere(
      (t) => t.apiValue == val,
      orElse: () => PaymentType.partial,
    );
  }

  String label(bool isTa) {
    if (!isTa) {
      return switch (this) {
        PaymentType.advance => 'Advance',
        PaymentType.partial => 'Partial',
        PaymentType.balance => 'Balance',
        PaymentType.refund => 'Refund',
      };
    }
    return switch (this) {
      PaymentType.advance => 'முன்பணம்',
      PaymentType.partial => 'பகுதி',
      PaymentType.balance => 'மீதி',
      PaymentType.refund => 'திரும்பப் பெறுதல்',
    };
  }
}

enum PaymentMethod {
  cash('CASH'),
  upiManual('UPI_MANUAL'),
  cardManual('CARD_MANUAL'),
  other('OTHER');

  const PaymentMethod(this.apiValue);
  final String apiValue;

  static PaymentMethod fromApi(String val) {
    return PaymentMethod.values.firstWhere(
      (m) => m.apiValue == val,
      orElse: () => PaymentMethod.cash,
    );
  }

  String label(bool isTa) {
    if (!isTa) {
      return switch (this) {
        PaymentMethod.cash => 'Cash',
        PaymentMethod.upiManual => 'UPI (Manual)',
        PaymentMethod.cardManual => 'Card (Manual)',
        PaymentMethod.other => 'Other',
      };
    }
    return switch (this) {
      PaymentMethod.cash => 'பணம்',
      PaymentMethod.upiManual => 'UPI',
      PaymentMethod.cardManual => 'கார்டு',
      PaymentMethod.other => 'மற்றவை',
    };
  }
}

class OrderSummaryModel {
  const OrderSummaryModel({
    required this.dueTodayCount,
    required this.lateCount,
    required this.pendingBalancePaise,
    required this.activeOrderCount,
  });

  final int dueTodayCount;
  final int lateCount;
  final int pendingBalancePaise;
  final int activeOrderCount;

  factory OrderSummaryModel.fromJson(Map<String, dynamic> json) {
    return OrderSummaryModel(
      dueTodayCount: json['dueTodayCount'] as int? ?? 0,
      lateCount: json['lateCount'] as int? ?? 0,
      pendingBalancePaise: json['pendingBalancePaise'] as int? ?? 0,
      activeOrderCount: json['activeOrderCount'] as int? ?? 0,
    );
  }
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.qrToken,
    required this.customerId,
    required this.customerName,
    required this.phoneLast4,
    this.measurementId,
    this.measurementSnapshot,
    required this.garmentType,
    required this.quantity,
    this.notes,
    required this.dueDate,
    required this.pricePaise,
    required this.paidPaise,
    required this.balancePaise,
    required this.status,
    required this.isLate,
    required this.isDueToday,
  });

  final String id;
  final String orderNumber;
  final String qrToken;
  final String customerId;
  final String customerName;
  final String phoneLast4;
  final String? measurementId;
  final Map<String, dynamic>? measurementSnapshot;
  final String garmentType;
  final int quantity;
  final String? notes;
  final DateTime dueDate;
  final int pricePaise;
  final int paidPaise;
  final int balancePaise;
  final OrderStatus status;
  final bool isLate;
  final bool isDueToday;

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      id: json['id'] as String,
      orderNumber: json['orderNumber'] as String? ?? '',
      qrToken: json['qrToken'] as String? ?? '',
      customerId: json['customerId'] as String,
      customerName: json['customerName'] as String? ?? '',
      phoneLast4: json['phoneLast4'] as String? ?? '0000',
      measurementId: json['measurementId'] as String?,
      measurementSnapshot: json['measurementSnapshot'] as Map<String, dynamic>?,
      garmentType: json['garmentType'] as String? ?? '',
      quantity: json['quantity'] as int? ?? 1,
      notes: json['notes'] as String?,
      dueDate: DateTime.parse(json['dueDate'] as String),
      pricePaise: json['pricePaise'] as int? ?? 0,
      paidPaise: json['paidPaise'] as int? ?? 0,
      balancePaise: json['balancePaise'] as int? ?? 0,
      status: OrderStatus.fromApi(json['status'] as String? ?? 'RECEIVED'),
      isLate: json['isLate'] as bool? ?? false,
      isDueToday: json['isDueToday'] as bool? ?? false,
    );
  }
}

class OrderStatusHistoryEntry {
  const OrderStatusHistoryEntry({
    required this.id,
    this.fromStatus,
    required this.toStatus,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final OrderStatus? fromStatus;
  final OrderStatus toStatus;
  final String? notes;
  final DateTime createdAt;

  factory OrderStatusHistoryEntry.fromJson(Map<String, dynamic> json) {
    final fromRaw = json['fromStatus'] as String?;
    return OrderStatusHistoryEntry(
      id: json['id'] as String,
      fromStatus: fromRaw != null ? OrderStatus.fromApi(fromRaw) : null,
      toStatus: OrderStatus.fromApi(json['toStatus'] as String? ?? 'RECEIVED'),
      notes: json['notes'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class PaymentRecordModel {
  const PaymentRecordModel({
    required this.id,
    required this.amountPaise,
    required this.paymentType,
    required this.method,
    this.notes,
    required this.paidAt,
  });

  final String id;
  final int amountPaise;
  final PaymentType paymentType;
  final PaymentMethod method;
  final String? notes;
  final DateTime paidAt;

  factory PaymentRecordModel.fromJson(Map<String, dynamic> json) {
    return PaymentRecordModel(
      id: json['id'] as String,
      amountPaise: json['amountPaise'] as int? ?? 0,
      paymentType: PaymentType.fromApi(json['paymentType'] as String? ?? 'PARTIAL'),
      method: PaymentMethod.fromApi(json['method'] as String? ?? 'CASH'),
      notes: json['notes'] as String?,
      paidAt: DateTime.parse(json['paidAt'] as String),
    );
  }
}

class OrderPhotoModel {
  const OrderPhotoModel({
    required this.id,
    required this.orderId,
    required this.kind,
    required this.mimeType,
    required this.sizeBytes,
  });

  final String id;
  final String orderId;
  final String kind;
  final String mimeType;
  final int sizeBytes;

  factory OrderPhotoModel.fromJson(Map<String, dynamic> json) {
    return OrderPhotoModel(
      id: json['id'] as String,
      orderId: json['orderId'] as String,
      kind: json['kind'] as String? ?? 'CLOTH',
      mimeType: json['mimeType'] as String? ?? 'image/jpeg',
      sizeBytes: json['sizeBytes'] as int? ?? 0,
    );
  }
}

class NotificationLogModel {
  const NotificationLogModel({
    required this.id,
    required this.channel,
    required this.recipientLast4,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String channel;
  final String recipientLast4;
  final String message;
  final String status;
  final DateTime createdAt;

  factory NotificationLogModel.fromJson(Map<String, dynamic> json) {
    return NotificationLogModel(
      id: json['id'] as String,
      channel: json['channel'] as String? ?? 'SMS_MOCK',
      recipientLast4: json['recipientLast4'] as String? ?? '0000',
      message: json['message'] as String? ?? '',
      status: json['status'] as String? ?? 'MOCK_SENT',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class OrderDetailModel {
  const OrderDetailModel({
    required this.order,
    required this.statusHistory,
    required this.payments,
    required this.photos,
    required this.notifications,
  });

  final OrderModel order;
  final List<OrderStatusHistoryEntry> statusHistory;
  final List<PaymentRecordModel> payments;
  final List<OrderPhotoModel> photos;
  final List<NotificationLogModel> notifications;

  factory OrderDetailModel.fromJson(Map<String, dynamic> json) {
    return OrderDetailModel(
      order: OrderModel.fromJson(json),
      statusHistory: (json['statusHistory'] as List<dynamic>? ?? [])
          .map((e) => OrderStatusHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: (json['payments'] as List<dynamic>? ?? [])
          .map((e) => PaymentRecordModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      photos: (json['photos'] as List<dynamic>? ?? [])
          .map((e) => OrderPhotoModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      notifications: (json['notifications'] as List<dynamic>? ?? [])
          .map((e) => NotificationLogModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
