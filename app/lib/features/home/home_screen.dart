import 'package:flutter/material.dart';
import '../../core/models/user_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.language,
  });

  final UserModel user;
  final String language;

  bool get _isTa => language == 'ta';

  @override
  Widget build(BuildContext context) {
    final greeting = user.displayName.isNotEmpty
        ? (_isTa ? 'வணக்கம், ${user.displayName}' : 'Welcome, ${user.displayName}')
        : (_isTa ? 'ThaiyalSync-க்கு வரவேற்கிறோம்' : 'Welcome to ThaiyalSync');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greeting,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isTa
                        ? 'ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'
                        : 'Measure once, stitch always.',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: user.roles.map((entry) {
                      final isPending = entry.status == RoleStatus.pending;
                      return Chip(
                        avatar: Icon(
                          isPending ? Icons.hourglass_top : Icons.check_circle,
                          size: 16,
                          color: isPending
                              ? AppColors.warning
                              : AppColors.success,
                        ),
                        label: Text(
                          '${entry.role.apiValue.replaceAll('_', ' ')}'
                          '${isPending ? ' (Pending)' : ''}',
                        ),
                        backgroundColor: AppColors.background,
                        side: const BorderSide(color: AppColors.border),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              child: EmptyStateView(
                icon: Icons.checkroom_outlined,
                title: _isTa
                    ? 'ஆர்டர் சுருக்கம் கட்டம் 3-ல் வரும்'
                    : 'Order summary arrives in Phase 3',
                subtitle: _isTa
                    ? 'இன்றைய ஆர்டர்கள், தாமதமான ஆர்டர்கள் மற்றும் நிலுவை தொகை இங்கே காட்டப்படும்.'
                    : 'Orders due today, late orders, pending balance and New Order will appear here once Phase 3 is built.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
