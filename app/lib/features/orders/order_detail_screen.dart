import 'package:flutter/material.dart';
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
                                            _isTa ? 'நிலை மாற்று' : 'Update Status',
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
                                    ],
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
