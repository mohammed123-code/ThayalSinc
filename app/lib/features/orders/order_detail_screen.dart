import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'order_models.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.api,
    required this.orderId,
    required this.language,
  });

  final ApiClient api;
  final String orderId;
  final String language;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final _picker = ImagePicker();
  bool _loading = true;
  String? _error;
  OrderDetailModel? _detail;

  bool get _isTa => widget.language == 'ta';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await widget.api.get('/orders/${widget.orderId}')
          as Map<String, dynamic>;
      setState(() => _detail = OrderDetailModel.fromJson(raw));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus() async {
    if (_detail == null) return;
    OrderStatus selected = _detail!.order.status;
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(_isTa ? 'நிலையை மாற்று' : 'Update Status'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<OrderStatus>(
                initialValue: selected,
                items: OrderStatus.values
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(s.label(_isTa)),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selected = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: InputDecoration(
                  labelText: _isTa ? 'குறிப்பு' : 'Note (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_isTa ? 'ரத்துசெய்' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_isTa ? 'சேமி' : 'Update'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await widget.api.patch(
          '/orders/${widget.orderId}/status',
          body: {
            'status': selected.apiValue,
            'notes': notesCtrl.text.trim(),
          },
        );
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
    notesCtrl.dispose();
  }

  Future<void> _recordPayment() async {
    if (_detail == null) return;
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    PaymentType type = PaymentType.balance;
    PaymentMethod method = PaymentMethod.cash;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(_isTa ? 'கட்டணம் பதிவு செய்' : 'Record Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _isTa ? 'தொகை (₹)' : 'Amount (₹)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<PaymentType>(
                initialValue: type,
                items: PaymentType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(t.label(_isTa)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => type = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<PaymentMethod>(
                initialValue: method,
                items: PaymentMethod.values
                    .map(
                      (m) => DropdownMenuItem(
                        value: m,
                        child: Text(m.label(_isTa)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => method = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: InputDecoration(
                  labelText: _isTa ? 'குறிப்பு' : 'Note (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_isTa ? 'ரத்துசெய்' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_isTa ? 'சேமி' : 'Save'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final parsed = double.tryParse(amountCtrl.text.trim());
      if (parsed != null && parsed > 0) {
        try {
          await widget.api.post(
            '/orders/${widget.orderId}/payments',
            body: {
              'amountPaise': (parsed * 100).round(),
              'paymentType': type.apiValue,
              'method': method.apiValue,
              'notes': notesCtrl.text.trim(),
            },
          );
          await _load();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e.toString())),
            );
          }
        }
      }
    }
    amountCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _uploadPhoto(String kind) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final lower = picked.name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';

      await widget.api.postMultipart(
        '/orders/${widget.orderId}/photos',
        fields: {'kind': kind},
        fileBytes: bytes,
        filename: picked.name,
        mimeType: mime,
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _deletePhoto(String photoId) async {
    try {
      await widget.api.delete('/orders/${widget.orderId}/photos/$photoId');
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _sendReadyNotice() async {
    try {
      await widget.api.post('/orders/${widget.orderId}/notify-ready');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isTa
                  ? 'தயார் அறிவிப்பு (Mock SMS) பதிவு செய்யப்பட்டது.'
                  : 'Ready-for-pickup notice (Mock SMS) recorded.',
            ),
          ),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _detail?.order;

    return Scaffold(
      appBar: AppBar(
        title: Text(order?.orderNumber ?? (_isTa ? 'ஆர்டர்' : 'Order')),
      ),
      body: _loading
          ? LoadingStateView(message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...')
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SectionCard(
                              title:
                                  '${order!.garmentType} × ${order.quantity}',
                              subtitle:
                                  '${order.customerName} • ******${order.phoneLast4}',
                              trailing: StatusBadge(
                                label: order.status.label(_isTa),
                                icon: Icons.local_offer_outlined,
                                color: AppColors.maroon,
                                backgroundColor: AppColors.maroonTint,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 8,
                                    children: [
                                      StatusBadge(
                                        label:
                                            '${_isTa ? 'தேதி' : 'Due'}: ${order.dueDate.toLocal().toString().split(' ').first}',
                                        icon: Icons.calendar_today_outlined,
                                      ),
                                      if (order.isLate)
                                        StatusBadge(
                                          label: _isTa ? 'தாமதம்' : 'Late',
                                          icon: Icons.warning_amber_outlined,
                                          color: AppColors.error,
                                        ),
                                    ],
                                  ),
                                  if (order.notes != null &&
                                      order.notes!.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      order.notes!,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                  const StitchDivider(verticalPadding: 14),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      SizedBox(
                                        width: 170,
                                        child: FilledButton.icon(
                                          onPressed: _updateStatus,
                                          icon: const Icon(Icons.sync_outlined),
                                          label: Text(
                                            _isTa
                                                ? 'நிலை மாற்று'
                                                : 'Update Status',
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 190,
                                        child: OutlinedButton.icon(
                                          onPressed: _recordPayment,
                                          icon: const Icon(
                                            Icons.payments_outlined,
                                          ),
                                          label: Text(
                                            _isTa
                                                ? 'கட்டணம் பதிவு'
                                                : 'Record Payment',
                                          ),
                                        ),
                                      ),
                                      if (order.status == OrderStatus.ready)
                                        SizedBox(
                                          width: 220,
                                          child: OutlinedButton.icon(
                                            onPressed: _sendReadyNotice,
                                            icon: const Icon(
                                              Icons.sms_outlined,
                                            ),
                                            label: Text(
                                              _isTa
                                                  ? 'தயார் அறிவிப்பு அனுப்பு'
                                                  : 'Ready-for-Pickup SMS',
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa ? 'துணி மற்றும் வடிவமைப்பு புகைப்படங்கள்' : 'Cloth & Design Photos',
                              trailing: Wrap(
                                spacing: 8,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _uploadPhoto('CLOTH'),
                                    icon: const Icon(Icons.add_a_photo_outlined),
                                    label: Text(_isTa ? 'துணி' : 'Cloth'),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _uploadPhoto('DESIGN'),
                                    icon: const Icon(Icons.design_services_outlined),
                                    label: Text(_isTa ? 'வடிவம்' : 'Design'),
                                  ),
                                ],
                              ),
                              child: _detail!.photos.isEmpty
                                  ? Text(
                                      _isTa
                                          ? 'இன்னும் புகைப்படங்கள் இல்லை.'
                                          : 'No photos uploaded yet.',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    )
                                  : Wrap(
                                      spacing: 12,
                                      runSpacing: 12,
                                      children: _detail!.photos.map((photo) {
                                        return _PrivatePhotoTile(
                                          api: widget.api,
                                          orderId: order.id,
                                          photo: photo,
                                          isTa: _isTa,
                                          onDelete: () =>
                                              _deletePhoto(photo.id),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa ? 'ஆர்டர் QR டேக்' : 'Cloth Bundle QR Tag',
                              subtitle: _isTa
                                  ? 'பாதுகாப்பான சீரற்ற ID மட்டும் (தனிப்பட்ட தகவல் இல்லை)'
                                  : 'Contains only a random opaque ID (no personal data)',
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: QrImageView(
                                      data: order.qrToken,
                                      version: QrVersions.auto,
                                      size: 110,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          order.orderNumber,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        SelectableText(
                                          order.qrToken,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa ? 'கட்டண சுருக்கம்' : 'Payments',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 16,
                                    runSpacing: 10,
                                    children: [
                                      Text(
                                        '${_isTa ? 'விலை' : 'Price'}: ${formatRupees(order.pricePaise)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${_isTa ? 'செலுத்தியது' : 'Paid'}: ${formatRupees(order.paidPaise)}',
                                        style: const TextStyle(
                                          color: AppColors.success,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${_isTa ? 'மீதி' : 'Balance'}: ${formatRupees(order.balancePaise)}',
                                        style: TextStyle(
                                          color: order.balancePaise > 0
                                              ? AppColors.maroon
                                              : AppColors.success,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_detail!.payments.isNotEmpty) ...[
                                    const StitchDivider(verticalPadding: 14),
                                    ..._detail!.payments.map(
                                      (p) => ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          '${p.paymentType.label(_isTa)} — ${formatRupees(p.amountPaise)}',
                                        ),
                                        subtitle: Text(
                                          '${p.method.label(_isTa)} • ${p.paidAt.toLocal().toString().split(' ').first}',
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (_detail!.notifications.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              SectionCard(
                                title: _isTa ? 'அறிவிப்புகள்' : 'Pickup Notices',
                                child: Column(
                                  children: _detail!.notifications
                                      .map(
                                        (n) => ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: const Icon(
                                            Icons.sms_outlined,
                                            color: AppColors.maroon,
                                          ),
                                          title: Text(n.message),
                                          subtitle: Text(
                                            '${n.channel} • ******${n.recipientLast4} • ${n.status}',
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                            if (order.measurementSnapshot != null) ...[
                              const SizedBox(height: 16),
                              SectionCard(
                                title: _isTa
                                    ? 'பயன்படுத்திய அளவு (v${order.measurementSnapshot!['versionNumber']})'
                                    : 'Measurement Snapshot (v${order.measurementSnapshot!['versionNumber']})',
                                child: Wrap(
                                  spacing: 14,
                                  runSpacing: 8,
                                  children: ((order.measurementSnapshot!['values']
                                              as Map<String, dynamic>?) ??
                                          {})
                                      .entries
                                      .map(
                                        (e) => Text(
                                          '${e.key}: ${e.value} ${order.measurementSnapshot!['unitUsed']}',
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa ? 'நிலை வரலாறு' : 'Status History',
                              child: Column(
                                children: _detail!.statusHistory
                                    .map(
                                      (h) => ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                          Icons.history_outlined,
                                          color: AppColors.maroon,
                                        ),
                                        title: Text(h.toStatus.label(_isTa)),
                                        subtitle: Text(
                                          '${h.createdAt.toLocal().toString().split('.').first}'
                                          '${h.notes != null && h.notes!.isNotEmpty ? ' • ${h.notes}' : ''}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _PrivatePhotoTile extends StatefulWidget {
  const _PrivatePhotoTile({
    required this.api,
    required this.orderId,
    required this.photo,
    required this.isTa,
    required this.onDelete,
  });

  final ApiClient api;
  final String orderId;
  final OrderPhotoModel photo;
  final bool isTa;
  final VoidCallback onDelete;

  @override
  State<_PrivatePhotoTile> createState() => _PrivatePhotoTileState();
}

class _PrivatePhotoTileState extends State<_PrivatePhotoTile> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = widget.api.getBytes(
      '/orders/${widget.orderId}/photos/${widget.photo.id}/file',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 110,
            child: FutureBuilder<Uint8List>(
              future: _bytesFuture,
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  return InkWell(
                    onTap: () {
                      showDialog<void>(
                        context: context,
                        builder: (ctx) => Dialog(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppBar(
                                title: Text(widget.photo.kind),
                                automaticallyImplyLeading: false,
                                actions: [
                                  IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () => Navigator.pop(ctx),
                                  ),
                                ],
                              ),
                              Flexible(
                                child: InteractiveViewer(
                                  child: Image.memory(
                                    snapshot.data!,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    child: Image.memory(snapshot.data!, fit: BoxFit.cover),
                  );
                }
                if (snapshot.hasError) {
                  return const Center(
                    child: Icon(Icons.broken_image_outlined,
                        color: AppColors.error),
                  );
                }
                return const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.maroon,
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.photo.kind,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: widget.onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
