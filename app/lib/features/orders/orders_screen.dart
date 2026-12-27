import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'order_detail_screen.dart';
import 'order_form_screen.dart';
import 'order_models.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    required this.api,
    required this.language,
  });

  final ApiClient api;
  final String language;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _searchController = TextEditingController();
  OrderStatus? _statusFilter;
  String? _dueFilter;
  bool _loading = true;
  String? _error;
  List<OrderModel> _orders = [];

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
      final params = <String, String>{};
      if (_statusFilter != null) params['status'] = _statusFilter!.apiValue;
      if (_dueFilter != null) params['dueFilter'] = _dueFilter!;
      final q = _searchController.text.trim();
      if (q.isNotEmpty) params['search'] = q;

      final queryStr = params.isEmpty
          ? ''
          : '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';

      final raw = await widget.api.get('/orders$queryStr') as List<dynamic>;
      setState(() {
        _orders = raw
            .map((e) => OrderModel.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreate() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderFormScreen(
          api: widget.api,
          language: widget.language,
        ),
      ),
    );
    if (created == true) _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 180,
                      child: FilledButton.icon(
                        onPressed: _openCreate,
                        icon: const Icon(Icons.add_outlined),
                        label: Text(_isTa ? 'புதிய ஆர்டர்' : 'New Order'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onSubmitted: (_) => _load(),
                    decoration: InputDecoration(
                      labelText: _isTa
                          ? 'ஆர்டர் எண், வாடிக்கையாளர் அல்லது ஆடை தேடு'
                          : 'Search order #, customer or garment',
                      prefixIcon: const Icon(Icons.search_outlined),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: _load,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: Text(_isTa ? 'அனைத்தும்' : 'All'),
                          selected: _statusFilter == null && _dueFilter == null,
                          selectedColor: AppColors.maroonTint,
                          onSelected: (_) {
                            setState(() {
                              _statusFilter = null;
                              _dueFilter = null;
                            });
                            _load();
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(_isTa ? 'தாமதம்' : 'Late'),
                          selected: _dueFilter == 'late',
                          selectedColor: AppColors.maroonTint,
                          onSelected: (_) {
                            setState(() {
                              _dueFilter = 'late';
                              _statusFilter = null;
                            });
                            _load();
                          },
                        ),
                        const SizedBox(width: 8),
                        ...OrderStatus.values.map(
                          (s) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(s.label(_isTa)),
                              selected: _statusFilter == s,
                              selectedColor: AppColors.maroonTint,
                              onSelected: (_) {
                                setState(() {
                                  _statusFilter = s;
                                  _dueFilter = null;
                                });
                                _load();
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(),
        Expanded(
          child: _loading
              ? LoadingStateView(message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...')
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _load)
                  : _orders.isEmpty
                      ? EmptyStateView(
                          icon: Icons.receipt_long_outlined,
                          title: _isTa ? 'ஆர்டர்கள் இல்லை' : 'No orders yet',
                          subtitle: _isTa
                              ? 'புதிய ஆர்டரை உருவாக்கி தொடங்குங்கள்.'
                              : 'Create a new order to start tracking stitching and payments.',
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(20),
                            itemCount: _orders.length,
                            itemBuilder: (context, index) {
                              final o = _orders[index];
                              final dueStr =
                                  o.dueDate.toLocal().toString().split(' ').first;
                              return Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 880),
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Material(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () async {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => OrderDetailScreen(
                                                api: widget.api,
                                                orderId: o.id,
                                                language: widget.language,
                                              ),
                                            ),
                                          );
                                          _load();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: AppColors.border,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    '${o.customerName} — ${o.garmentType} (×${o.quantity})',
                                                    style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  StatusBadge(
                                                    label: o.status.label(_isTa),
                                                    icon: Icons
                                                        .local_offer_outlined,
                                                    color: AppColors.maroon,
                                                    backgroundColor:
                                                        AppColors.maroonTint,
                                                  ),
                                                  if (o.isLate)
                                                    StatusBadge(
                                                      label: _isTa
                                                          ? 'தாமதம்'
                                                          : 'Late',
                                                      icon: Icons
                                                          .warning_amber_outlined,
                                                      color: AppColors.error,
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                '${o.orderNumber} • ${_isTa ? 'தேதி' : 'Due'}: $dueStr • '
                                                '${_isTa ? 'விலை' : 'Price'}: ${formatRupees(o.pricePaise)} • '
                                                '${_isTa ? 'மீதி' : 'Balance'}: ${formatRupees(o.balancePaise)}',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}
