import 'package:flutter/material.dart';
import '../../core/models/user_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.language,
  });

  final UserModel user;
  final String language;

  bool get _isTa => language == 'ta';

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

  @override
  Widget build(BuildContext context) {
    final greeting = user.displayName.isNotEmpty
        ? (_isTa
            ? 'வணக்கம், ${user.displayName}'
            : 'Welcome, ${user.displayName}')
        : (_isTa ? 'ThaiyalSync-க்கு வரவேற்கிறோம்' : 'Welcome to ThaiyalSync');

    final isTailor = user.isTailorOrOwner;
    final orderSubtitle = isTailor
        ? (_isTa
            ? 'இன்றைய ஆர்டர்கள், தாமதமான ஆர்டர்கள், நிலுவை தொகை மற்றும் புதிய ஆர்டர் விரைவில் இங்கே காட்டப்படும்.'
            : 'Orders due today, late orders, pending balance and New Order will appear here soon.')
        : (_isTa
            ? 'உங்கள் தையல் ஆர்டர்கள், நிலை புதுப்பிப்புகள் மற்றும் பெற்றுக்கொள்ளும் அறிவிப்புகள் விரைவில் இங்கே காட்டப்படும்.'
            : 'Your stitching orders, status updates and pickup notices will appear here soon.');

    return SingleChildScrollView(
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: SewingMachineBanner(
                        height: 58,
                        caption: _isTa
                            ? 'ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'
                            : 'Measure once, stitch always.',
                      ),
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
                          if (user.roles.isNotEmpty) ...[
                            const StitchDivider(verticalPadding: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: user.roles.map((entry) {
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
              SectionCard(
                title: isTailor
                    ? (_isTa ? 'ஆர்டர் சுருக்கம்' : 'Order Summary')
                    : (_isTa ? 'என் ஆர்டர்கள்' : 'My Orders'),
                subtitle: _isTa ? 'விரைவில் வருகிறது' : 'Coming soon',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: EmptyStateView(
                    icon: Icons.checkroom_outlined,
                    title: _isTa
                        ? 'இன்னும் ஆர்டர்கள் இல்லை'
                        : 'No orders yet',
                    subtitle: orderSubtitle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
