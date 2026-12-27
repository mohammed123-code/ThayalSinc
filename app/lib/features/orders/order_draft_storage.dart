import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineOrderDraft {
  const OfflineOrderDraft({
    required this.clientDraftId,
    required this.customerId,
    required this.customerName,
    this.measurementId,
    required this.garmentType,
    required this.quantity,
    this.notes,
    required this.dueDateIso,
    required this.pricePaise,
    required this.advancePaise,
    required this.advanceMethod,
    required this.createdAtIso,
  });

  final String clientDraftId;
  final String customerId;
  final String customerName;
  final String? measurementId;
  final String garmentType;
  final int quantity;
  final String? notes;
  final String dueDateIso;
  final int pricePaise;
  final int advancePaise;
  final String advanceMethod;
  final String createdAtIso;

  Map<String, dynamic> toApiPayload() => {
        'customerId': customerId,
        'clientDraftId': clientDraftId,
        if (measurementId != null) 'measurementId': measurementId,
        'garmentType': garmentType,
        'quantity': quantity,
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
        'dueDate': dueDateIso,
        'pricePaise': pricePaise,
        'advancePaise': advancePaise,
        if (advancePaise > 0) 'advanceMethod': advanceMethod,
      };

  Map<String, dynamic> toJson() => {
        'clientDraftId': clientDraftId,
        'customerId': customerId,
        'customerName': customerName,
        'measurementId': measurementId,
        'garmentType': garmentType,
        'quantity': quantity,
        'notes': notes,
        'dueDateIso': dueDateIso,
        'pricePaise': pricePaise,
        'advancePaise': advancePaise,
        'advanceMethod': advanceMethod,
        'createdAtIso': createdAtIso,
      };

  factory OfflineOrderDraft.fromJson(Map<String, dynamic> json) {
    return OfflineOrderDraft(
      clientDraftId: json['clientDraftId'] as String,
      customerId: json['customerId'] as String,
      customerName: json['customerName'] as String? ?? '',
      measurementId: json['measurementId'] as String?,
      garmentType: json['garmentType'] as String? ?? '',
      quantity: json['quantity'] as int? ?? 1,
      notes: json['notes'] as String?,
      dueDateIso: json['dueDateIso'] as String,
      pricePaise: json['pricePaise'] as int? ?? 0,
      advancePaise: json['advancePaise'] as int? ?? 0,
      advanceMethod: json['advanceMethod'] as String? ?? 'CASH',
      createdAtIso: json['createdAtIso'] as String,
    );
  }
}

class OrderDraftStorage {
  static const _key = 'thaiyalsync_offline_order_drafts_v1';

  Future<List<OfflineOrderDraft>> listDrafts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => OfflineOrderDraft.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveDraft(OfflineOrderDraft draft) async {
    final existing = await listDrafts();
    final filtered =
        existing.where((d) => d.clientDraftId != draft.clientDraftId).toList();
    filtered.insert(0, draft);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(filtered.map((d) => d.toJson()).toList()),
    );
  }

  Future<void> removeDraft(String clientDraftId) async {
    final existing = await listDrafts();
    final filtered =
        existing.where((d) => d.clientDraftId != clientDraftId).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(filtered.map((d) => d.toJson()).toList()),
    );
  }
}
