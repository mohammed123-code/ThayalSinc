import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'customer_detail_screen.dart';
import 'customer_form_screen.dart';
import 'customer_models.dart';
import 'templates_screen.dart';

enum _CustomerFilter { all, recheckDue, archived }

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    required this.api,
    required this.language,
    required this.defaultUnit,
  });

  final ApiClient api;
  final String language;
  final String defaultUnit;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchController = TextEditingController();
  _CustomerFilter _filter = _CustomerFilter.all;
  bool _loading = true;
  String? _error;
  List<CustomerModel> _customers = [];
  List<RecheckDueItem> _recheckDue = [];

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
      final query = _searchController.text.trim();
      if (_filter == _CustomerFilter.recheckDue) {
        final raw = await widget.api.get('/measurements/recheck-due')
            as List<dynamic>;
        setState(() {
          _recheckDue = raw
              .map((e) => RecheckDueItem.fromJson(e as Map<String, dynamic>))
              .toList();
        });
      } else {
        final path = query.isNotEmpty
            ? '/customers/search?q=${Uri.encodeQueryComponent(query)}'
            : '/customers?archived=${_filter == _CustomerFilter.archived}';
        final raw = await widget.api.get(path) as List<dynamic>;
        setState(() {
          _customers = raw
              .map((e) => CustomerModel.fromJson(e as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateCustomer() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerFormScreen(
          api: widget.api,
          language: widget.language,
        ),
      ),
    );
    if (created == true) _load();
  }

  Future<void> _openCustomerDetail(String customerId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerDetailScreen(
          api: widget.api,
          customerId: customerId,
          language: widget.language,
          defaultUnit: widget.defaultUnit,
        ),
      ),
    );
    _load();
  }

  Future<void> _openTemplates() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemplatesScreen(
          api: widget.api,
          language: widget.language,
        ),
      ),
    );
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
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 190,
                        child: FilledButton.icon(
                          onPressed: _openCreateCustomer,
                          icon: const Icon(Icons.person_add_outlined),
                          label: Text(
                            _isTa ? 'புதிய வாடிக்கையாளர்' : 'Add Customer',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: OutlinedButton.icon(
                          onPressed: _openTemplates,
                          icon: const Icon(Icons.straighten_outlined),
                          label: Text(
                            _isTa ? 'அளவு வார்ப்புருக்கள்' : 'Templates',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onSubmitted: (_) => _load(),
                    decoration: InputDecoration(
                      labelText: _isTa
                          ? 'பெயர் அல்லது தொலைபேசி எண்ணால் தேடவும்'
                          : 'Search by name or phone number',
                      prefixIcon: const Icon(Icons.search_outlined),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: _load,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(_isTa ? 'அனைவரும்' : 'All'),
                        selected: _filter == _CustomerFilter.all,
                        selectedColor: AppColors.maroonTint,
                        onSelected: (_) {
                          setState(() => _filter = _CustomerFilter.all);
                          _load();
                        },
                      ),
                      ChoiceChip(
                        label: Text(
                          _isTa ? 'மறுசரிபார்ப்பு தேவை' : 'Re-check due',
                        ),
                        selected: _filter == _CustomerFilter.recheckDue,
                        selectedColor: AppColors.maroonTint,
                        onSelected: (_) {
                          setState(() => _filter = _CustomerFilter.recheckDue);
                          _load();
                        },
                      ),
                      ChoiceChip(
                        label: Text(_isTa ? 'காப்பகம்' : 'Archived'),
                        selected: _filter == _CustomerFilter.archived,
                        selectedColor: AppColors.maroonTint,
                        onSelected: (_) {
                          setState(() => _filter = _CustomerFilter.archived);
                          _load();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(),
        Expanded(
          child: _loading
              ? LoadingStateView(
                  message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...',
                )
              : _error != null
                  ? ErrorStateView(
                      message: _error!,
                      onRetry: _load,
                      retryLabel: _isTa ? 'மீண்டும் முயற்சி செய்' : 'Retry',
                    )
                  : _filter == _CustomerFilter.recheckDue
                      ? _buildRecheckList()
                      : _buildCustomerList(),
        ),
      ],
    );
  }

  Widget _buildCustomerList() {
    if (_customers.isEmpty) {
      return EmptyStateView(
        icon: Icons.people_outline,
        title: _isTa
            ? 'வாடிக்கையாளர்கள் இன்னும் இல்லை'
            : 'No customers yet',
        subtitle: _isTa
            ? 'புதிய வாடிக்கையாளரைச் சேர்த்து அளவுகளைப் பதிவு செய்யுங்கள்.'
            : 'Add your first customer to start saving measurements.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: _customers.length,
        itemBuilder: (context, index) {
          final c = _customers[index];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openCustomerDetail(c.id),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.maroonTint,
                            foregroundColor: AppColors.maroon,
                            child: Text(
                              c.name.isNotEmpty
                                  ? c.name[0].toUpperCase()
                                  : '?',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      c.name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    if (!c.isFamilyPrimary &&
                                        c.relationship != null)
                                      StatusBadge(
                                        label: c.relationship!,
                                        icon: Icons.family_restroom_outlined,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  c.phone,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppColors.textSecondary,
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
    );
  }

  Widget _buildRecheckList() {
    if (_recheckDue.isEmpty) {
      return EmptyStateView(
        icon: Icons.check_circle_outline,
        title: _isTa
            ? 'மறுசரிபார்ப்பு நிலுவை இல்லை'
            : 'No measurements due for re-check',
        subtitle: _isTa
            ? 'அனைத்து வாடிக்கையாளர் அளவுகளும் புதுப்பித்த நிலையில் உள்ளன.'
            : 'All customer measurements are up to date.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: _recheckDue.length,
        itemBuilder: (context, index) {
          final item = _recheckDue[index];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openCustomerDetail(item.customerId),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.customerName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${item.templateName(_isTa)} • ******${item.phoneLast4}',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: _isTa ? 'மறுசரிபார்ப்பு' : 'Re-check due',
                            icon: Icons.schedule_outlined,
                            color: AppColors.warning,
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
    );
  }
}
