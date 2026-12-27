import 'package:flutter/material.dart';
import '../../core/models/user_model.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import '../orders/order_form_screen.dart';
import '../orders/order_models.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.api,
    required this.user,
    required this.language,
    this.onOrderCreated,
  });

  final ApiClient api;
  final UserModel user;
  final String language;
  final VoidCallback? onOrderCreated;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loadingSummary = false;
  String? _summaryError;
  OrderSummaryModel? _summary;

  bool get _isTa => widget.language == 'ta';

  @override
  void initState() {
    super.initState();
    if (widget.user.isTailorOrOwner) {
      _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    setState(() {
      _loadingSummary = true;
      _summaryError = null;
    });
    try {
      final raw = await widget.api.get('/orders/summary') as Map<String, dynamic>;
      if (mounted) {
        setState(() => _summary = OrderSummaryModel.fromJson(raw));
      }
    } catch (e) {
      if (mounted) setState(() => _summaryError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingSummary = false);
    }
  }

  String _roleLabel(AppRole role) {
    if (!_isTa) {
      return switch (role) {
        AppRole.customer => 'Customer',
        AppRole.homeTailor => 'Home Tailor',
        AppRole.orgOwner => 'Organisation Owner',
        AppRole.orgTailor => 'Organisation Tailor',
        AppRole.serviceProvider => 'Service Provider',
        AppRole.admin => 'Admin',
      };
    }
    return switch (role) {
      AppRole.customer => 'வாடிக்கையாளர்',
      AppRole.homeTailor => 'வீட்டுத் தையல்காரர்',
      AppRole.orgOwner => 'நிறுவன உரிமையாளர்',
      AppRole.orgTailor => 'நிறுவனத் தையல்காரர்',
      AppRole.serviceProvider => 'சேவை வழங்குநர்',
      AppRole.admin => 'நிர்வாகி',
    };
  }

  Widget _statBox({
    required String label,
    required String value,
    required IconData icon,
    Color valueColor = AppColors.textPrimary,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.maroon),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final greeting = widget.user.displayName.isNotEmpty
        ? (_isTa
            ? 'வணக்கம், ${widget.user.displayName}'
            : 'Welcome, ${widget.user.displayName}')
        : (_isTa ? 'ThaiyalSync-க்கு வரவேற்கிறோம்' : 'Welcome to ThaiyalSync');

    final isTailor = widget.user.isTailorOrOwner;

    return RefreshIndicator(
      onRefresh: isTailor ? _loadSummary : () async {},
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: SewingMachineBanner(height: 58),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greeting,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isTa
                                  ? 'ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'
                                  : 'Measure once, stitch always.',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (widget.user.roles.isNotEmpty) ...[
                              const StitchDivider(verticalPadding: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: widget.user.roles.map((entry) {
                                  final isPending =
                                      entry.status == RoleStatus.pending;
                                  final isRejected =
                                      entry.status == RoleStatus.rejected;
                                  final label = _roleLabel(entry.role);
                                  return StatusBadge(
                                    label: isPending
                                        ? (_isTa
                                            ? '$label (ஒப்புதல் தேவை)'
                                            : '$label (Pending)')
                                        : isRejected
                                            ? (_isTa
                                                ? '$label (நிராகரிக்கப்பட்டது)'
                                                : '$label (Rejected)')
                                            : label,
                                    icon: isPending
                                        ? Icons.hourglass_empty_outlined
                                        : isRejected
                                            ? Icons.cancel_outlined
                                            : Icons.check_circle_outline,
                                    color: isPending
                                        ? AppColors.warning
                                        : isRejected
                                            ? AppColors.error
                                            : AppColors.success,
                                    backgroundColor: AppColors.background,
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (isTailor)
                  SectionCard(
                    title: _isTa ? 'இன்றைய நிலை' : 'Today at a Glance',
                    trailing: SizedBox(
                      width: 150,
                      child: FilledButton.icon(
                        onPressed: () async {
                          final created = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => OrderFormScreen(
                                api: widget.api,
                                language: widget.language,
                              ),
                            ),
                          );
                          if (created == true) {
                            _loadSummary();
                            widget.onOrderCreated?.call();
                          }
                        },
                        icon: const Icon(Icons.add_outlined, size: 18),
                        label: Text(_isTa ? 'புதிய ஆர்டர்' : 'New order'),
                      ),
                    ),
                    child: _loadingSummary
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: LoadingStateView(),
                          )
                        : _summaryError != null
                            ? ErrorStateView(
                                message: _summaryError!,
                                onRetry: _loadSummary,
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final cols = constraints.maxWidth >= 540 ? 3 : 1;
                                  final summary = _summary ??
                                      const OrderSummaryModel(
                                        dueTodayCount: 0,
                                        lateCount: 0,
                                        pendingBalancePaise: 0,
                                        activeOrderCount: 0,
                                      );
                                  final cards = [
                                    _statBox(
                                      label: _isTa
                                          ? 'இன்று தர வேண்டியவை'
                                          : 'Orders due today',
                                      value: '${summary.dueTodayCount}',
                                      icon: Icons.today_outlined,
                                    ),
                                    _statBox(
                                      label: _isTa
                                          ? 'தாமதமான ஆர்டர்கள்'
                                          : 'Late orders',
                                      value: '${summary.lateCount}',
                                      icon: Icons.warning_amber_outlined,
                                      valueColor: summary.lateCount > 0
                                          ? AppColors.error
                                          : AppColors.textPrimary,
                                    ),
                                    _statBox(
                                      label: _isTa
                                          ? 'நிலுவை தொகை'
                                          : 'Pending balance',
                                      value: formatRupees(
                                        summary.pendingBalancePaise,
                                      ),
                                      icon: Icons.payments_outlined,
                                      valueColor:
                                          summary.pendingBalancePaise > 0
                                              ? AppColors.maroon
                                              : AppColors.textPrimary,
                                    ),
                                  ];

                                  if (cols == 1) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: cards
                                          .map(
                                            (c) => Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 10,
                                              ),
                                              child: c,
                                            ),
                                          )
                                          .toList(),
                                    );
                                  }

                                  return Row(
                                    children: [
                                      Expanded(child: cards[0]),
                                      const SizedBox(width: 12),
                                      Expanded(child: cards[1]),
                                      const SizedBox(width: 12),
                                      Expanded(child: cards[2]),
                                    ],
                                  );
                                },
                              ),
                  )
                else
                  SectionCard(
                    title: _isTa ? 'என் ஆர்டர்கள்' : 'My Orders',
                    subtitle: _isTa ? 'விரைவில் வருகிறது' : 'Coming soon',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: EmptyStateView(
                        icon: Icons.checkroom_outlined,
                        title: _isTa ? 'இன்னும் ஆர்டர்கள் இல்லை' : 'No orders yet',
                        subtitle: _isTa
                            ? 'உங்கள் தையல் ஆர்டர்கள், நிலை புதுப்பிப்புகள் மற்றும் பெற்றுக்கொள்ளும் அறிவிப்புகள் விரைவில் இங்கே காட்டப்படும்.'
                            : 'Your stitching orders, status updates and pickup notices will appear here soon.',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
