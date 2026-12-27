import 'package:flutter/material.dart';
import '../../core/models/user_model.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tailor_widgets.dart';

/// Multi-role signup selection.
/// Only allows: CUSTOMER, HOME_TAILOR, ORG_OWNER, and SERVICE_PROVIDER (pending).
/// ORG_TAILOR is invitation-only and ADMIN is never self-selectable.
class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({
    super.key,
    required this.api,
    required this.language,
    required this.onRolesSaved,
  });

  final ApiClient api;
  final String language;
  final ValueChanged<UserModel> onRolesSaved;

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  final Set<AppRole> _selected = {};
  bool _saving = false;
  String? _error;

  bool get _isTa => widget.language == 'ta';

  Future<void> _submit() async {
    if (_selected.isEmpty) {
      setState(() {
        _error = _isTa
            ? 'குறைந்தது ஒரு பொறுப்பைத் தேர்ந்தெடுக்கவும்.'
            : 'Please select at least one role.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final res = await widget.api.post(
        '/users/me/roles',
        body: {'roles': _selected.map((r) => r.apiValue).toList()},
      ) as Map<String, dynamic>;
      widget.onRolesSaved(UserModel.fromJson(res));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _roleCard({
    required AppRole role,
    required IconData icon,
    required String title,
    required String description,
    String? badge,
  }) {
    final isSelected = _selected.contains(role);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: isSelected ? AppColors.maroonTint : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            setState(() {
              if (isSelected) {
                _selected.remove(role);
              } else {
                _selected.add(role);
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? AppColors.maroon : AppColors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    icon,
                    color:
                        isSelected ? AppColors.maroon : AppColors.textSecondary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (badge != null)
                            StatusBadge(
                              label: badge,
                              icon: Icons.hourglass_empty_outlined,
                              color: AppColors.warning,
                              backgroundColor: AppColors.background,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  value: isSelected,
                  activeColor: AppColors.maroon,
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _selected.add(role);
                      } else {
                        _selected.remove(role);
                      }
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isTa ? 'பொறுப்புகளைத் தேர்ந்தெடுக்கவும்' : 'Select roles'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SewingMachineBanner(
                    height: 58,
                    caption: _isTa
                        ? 'ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'
                        : 'Measure once, stitch always.',
                  ),
                  const SizedBox(height: 10),
                  const MeasuringTapeRule(height: 8),
                  const SizedBox(height: 14),
                  Text(
                    _isTa
                        ? 'ThaiyalSync-ஐ எவ்வாறு பயன்படுத்துவீர்கள்?'
                        : 'How will you use ThaiyalSync?',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isTa
                        ? 'ஒன்றுக்கும் மேற்பட்ட பொறுப்புகளைத் தேர்ந்தெடுக்கலாம். நிறுவனத் தையல்காரர் அழைப்பின் மூலம் மட்டுமே சேர்க்கப்படுவர்.'
                        : 'You can select more than one role. Organisation Tailors join by invitation only.',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const StitchDivider(verticalPadding: 16),
                  _roleCard(
                    role: AppRole.customer,
                    icon: Icons.person_outline,
                    title: _isTa ? 'வாடிக்கையாளர்' : 'Customer',
                    description: _isTa
                        ? 'உங்கள் அளவுகள், ஆர்டர்கள் மற்றும் கோரிக்கைகளைப் பார்க்கவும்.'
                        : 'View your measurements, orders and requests.',
                  ),
                  _roleCard(
                    role: AppRole.homeTailor,
                    icon: Icons.content_cut_outlined,
                    title: _isTa ? 'வீட்டுத் தையல்காரர்' : 'Home Tailor',
                    description: _isTa
                        ? 'வாடிக்கையாளர்கள், ஆர்டர்கள் மற்றும் இயந்திரங்களை நிர்வகிக்கவும்.'
                        : 'Manage your customers, orders and machines.',
                  ),
                  _roleCard(
                    role: AppRole.orgOwner,
                    icon: Icons.store_outlined,
                    title: _isTa ? 'நிறுவன உரிமையாளர்' : 'Organisation Owner',
                    description: _isTa
                        ? 'தையல்காரர்களைச் சேர்த்து பணிகளைப் பகிரவும்.'
                        : 'Add tailors, assign work and track progress.',
                  ),
                  _roleCard(
                    role: AppRole.serviceProvider,
                    icon: Icons.build_outlined,
                    title: _isTa ? 'சேவை வழங்குநர்' : 'Service Provider',
                    badge: _isTa ? 'ஒப்புதல் தேவை' : 'Needs approval',
                    description: _isTa
                        ? 'செயல்பாட்டிற்கு நிர்வாகியின் ஒப்புதல் தேவை.'
                        : 'Submits a pending request for admin approval.',
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: Text(
                      _saving
                          ? (_isTa ? 'சேமிக்கிறது...' : 'Saving...')
                          : (_isTa ? 'தொடரவும்' : 'Continue'),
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
