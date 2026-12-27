import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import '../orders/order_form_screen.dart';
import 'customer_form_screen.dart';
import 'customer_models.dart';
import 'measurement_entry_screen.dart';
import 'measurement_history_screen.dart';

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({
    super.key,
    required this.api,
    required this.customerId,
    required this.language,
    required this.defaultUnit,
  });

  final ApiClient api;
  final String customerId;
  final String language;
  final String defaultUnit;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  bool _loading = true;
  String? _error;
  CustomerModel? _customer;
  List<CustomerModel> _family = [];
  List<MeasurementModel> _latest = [];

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
      final detail = await widget.api.get('/customers/${widget.customerId}')
          as Map<String, dynamic>;
      final latestRaw = await widget.api
              .get('/customers/${widget.customerId}/measurements')
          as List<dynamic>;

      setState(() {
        _customer =
            CustomerModel.fromJson(detail['customer'] as Map<String, dynamic>);
        _family = (detail['familyMembers'] as List<dynamic>? ?? [])
            .map((e) => CustomerModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _latest = latestRaw
            .map((e) => MeasurementModel.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _archiveToggle() async {
    if (_customer == null) return;
    try {
      if (_customer!.isArchived) {
        await widget.api.patch(
          '/customers/${_customer!.id}',
          body: {'isArchived': false},
        );
      } else {
        await widget.api.patch(
          '/customers/${_customer!.id}',
          body: {'isArchived': true},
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_customer?.name ?? (_isTa ? 'வாடிக்கையாளர்' : 'Customer')),
        actions: [
          if (_customer != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CustomerFormScreen(
                      api: widget.api,
                      language: widget.language,
                      existing: _customer,
                    ),
                  ),
                );
                if (updated == true) _load();
              },
            ),
        ],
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
                              title: _customer!.name,
                              subtitle: _customer!.phone,
                              trailing: StatusBadge(
                                label: _customer!.hasSmartphone
                                    ? (_isTa ? 'ஸ்மார்ட்போன்' : 'Smartphone')
                                    : (_isTa ? 'தையல்காரர் பதிவு' : 'Tailor-managed'),
                                icon: _customer!.hasSmartphone
                                    ? Icons.smartphone_outlined
                                    : Icons.storefront_outlined,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_customer!.notes != null &&
                                      _customer!.notes!.isNotEmpty) ...[
                                    Text(
                                      _customer!.notes!,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      SizedBox(
                                        width: 190,
                                        child: FilledButton.icon(
                                          onPressed: () async {
                                            final saved =
                                                await Navigator.push<bool>(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    MeasurementEntryScreen(
                                                  api: widget.api,
                                                  customerId: _customer!.id,
                                                  customerName:
                                                      _customer!.name,
                                                  language: widget.language,
                                                  defaultUnit:
                                                      widget.defaultUnit,
                                                ),
                                              ),
                                            );
                                            if (saved == true) _load();
                                          },
                                          icon: const Icon(
                                            Icons.straighten_outlined,
                                          ),
                                          label: Text(
                                            _isTa
                                                ? 'புதிய அளவு'
                                                : 'Add Measurement',
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 170,
                                        child: OutlinedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    MeasurementHistoryScreen(
                                                  api: widget.api,
                                                  customerId: _customer!.id,
                                                  customerName:
                                                      _customer!.name,
                                                  language: widget.language,
                                                  defaultUnit:
                                                      widget.defaultUnit,
                                                ),
                                              ),
                                            );
                                          },
                                          icon:
                                              const Icon(Icons.history_outlined),
                                          label: Text(
                                            _isTa ? 'வரலாறு' : 'History',
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 170,
                                        child: OutlinedButton.icon(
                                          onPressed: () async {
                                            await Navigator.push<bool>(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => OrderFormScreen(
                                                  api: widget.api,
                                                  language: widget.language,
                                                  initialCustomerId:
                                                      _customer!.id,
                                                  initialCustomerName:
                                                      _customer!.name,
                                                ),
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.receipt_long_outlined,
                                          ),
                                          label: Text(
                                            _isTa ? 'புதிய ஆர்டர்' : 'New order',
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
                              title: _isTa
                                  ? 'சமீபத்திய அளவுகள்'
                                  : 'Latest Measurements',
                              child: _latest.isEmpty
                                  ? Text(
                                      _isTa
                                          ? 'இன்னும் அளவுகள் பதிவு செய்யப்படவில்லை.'
                                          : 'No measurements recorded yet.',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    )
                                  : Column(
                                      children: _latest.map((m) {
                                        final dateStr = m.takenAt
                                            .toLocal()
                                            .toString()
                                            .split(' ')
                                            .first;
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: AppColors.background,
                                              borderRadius:
                                                  BorderRadius.circular(10),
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
                                                      '${m.templateName(_isTa)} (v${m.versionNumber})',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    StatusBadge(
                                                      label: dateStr,
                                                      icon: Icons
                                                          .calendar_today_outlined,
                                                    ),
                                                    if (m.isRecheckDue)
                                                      StatusBadge(
                                                        label: _isTa
                                                            ? 'மறுசரிபார்ப்பு தேவை'
                                                            : 'Re-check due',
                                                        icon: Icons
                                                            .schedule_outlined,
                                                        color:
                                                            AppColors.warning,
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Wrap(
                                                  spacing: 12,
                                                  runSpacing: 6,
                                                  children: m.snapshotFields
                                                      .where((f) => m.values
                                                          .containsKey(
                                                              f.fieldKey))
                                                      .map((f) {
                                                    final val =
                                                        m.values[f.fieldKey];
                                                    return Text(
                                                      '${f.label(_isTa)}: $val ${m.unitUsed}',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        color: AppColors
                                                            .textPrimary,
                                                      ),
                                                    );
                                                  }).toList(),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa
                                  ? 'குடும்ப உறுப்பினர்கள்'
                                  : 'Family Profiles',
                              trailing: TextButton.icon(
                                onPressed: () async {
                                  final added = await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => CustomerFormScreen(
                                        api: widget.api,
                                        language: widget.language,
                                        familyPrimaryCustomerId:
                                            _customer!.id,
                                      ),
                                    ),
                                  );
                                  if (added == true) _load();
                                },
                                icon: const Icon(Icons.person_add_outlined),
                                label: Text(_isTa ? 'சேர்' : 'Add'),
                              ),
                              child: Column(
                                children: _family.map((member) {
                                  final isCurrent = member.id == _customer!.id;
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(member.name),
                                    subtitle: Text(
                                      member.relationship ??
                                          (member.isFamilyPrimary
                                              ? 'Primary'
                                              : 'Family'),
                                    ),
                                    trailing: isCurrent
                                        ? StatusBadge(
                                            label: _isTa ? 'தற்போதைய' : 'Viewing',
                                            icon: Icons.check_circle_outline,
                                            color: AppColors.maroon,
                                          )
                                        : const Icon(Icons.chevron_right),
                                    onTap: isCurrent
                                        ? null
                                        : () {
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    CustomerDetailScreen(
                                                  api: widget.api,
                                                  customerId: member.id,
                                                  language: widget.language,
                                                  defaultUnit:
                                                      widget.defaultUnit,
                                                ),
                                              ),
                                            );
                                          },
                                  );
                                }).toList(),
                              ),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _archiveToggle,
                              icon: Icon(
                                _customer!.isArchived
                                    ? Icons.unarchive_outlined
                                    : Icons.archive_outlined,
                              ),
                              label: Text(
                                _customer!.isArchived
                                    ? (_isTa ? 'மீட்டமை' : 'Restore customer')
                                    : (_isTa ? 'காப்பகப்படுத்து' : 'Archive customer'),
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
