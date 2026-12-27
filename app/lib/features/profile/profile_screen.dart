import 'package:flutter/material.dart';
import '../../core/models/user_model.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tailor_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.api,
    required this.user,
    required this.language,
    required this.onLanguageChanged,
    required this.onUserUpdated,
    required this.onSignOut,
    required this.onOpenAdminConsole,
  });

  final ApiClient api;
  final UserModel user;
  final String language;
  final ValueChanged<String> onLanguageChanged;
  final ValueChanged<UserModel> onUserUpdated;
  final VoidCallback onSignOut;
  final VoidCallback onOpenAdminConsole;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameController;
  late String _unit;
  bool _saving = false;
  String? _statusMessage;

  bool get _isTa => widget.language == 'ta';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.displayName);
    _unit = widget.user.unitPreference;
  }

  Future<void> _saveProfile() async {
    setState(() {
      _saving = true;
      _statusMessage = null;
    });
    try {
      final res = await widget.api.patch(
        '/users/me',
        body: {
          'displayName': _nameController.text.trim(),
          'preferredLanguage': widget.language,
          'unitPreference': _unit,
        },
      ) as Map<String, dynamic>;
      widget.onUserUpdated(UserModel.fromJson(res));
      setState(() {
        _statusMessage = _isTa ? 'சுயவிவரம் சேமிக்கப்பட்டது.' : 'Profile saved.';
      });
    } catch (e) {
      setState(() => _statusMessage = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openDeletionDialog() async {
    final reasonController = TextEditingController();
    bool includesUnlinked = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(_isTa ? 'தரவு நீக்கக் கோரிக்கை' : 'Request data deletion'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: reasonController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _isTa
                      ? 'காரணம் (விருப்பத்திற்குரியது)'
                      : 'Reason (optional)',
                ),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: includesUnlinked,
                activeColor: AppColors.maroon,
                onChanged: (val) =>
                    setDialogState(() => includesUnlinked = val ?? false),
                title: Text(
                  _isTa
                      ? 'என் எண்ணில் உள்ள இணைக்கப்படாத பதிவுகளையும் நீக்கவும்'
                      : 'Also remove unlinked records saved under my phone',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              if (includesUnlinked)
                Text(
                  _isTa
                      ? 'இணைக்கப்படாத பதிவுகளை நீக்கும் முன் நிர்வாகி உரிமையைச் சரிபார்ப்பார்.'
                      : 'An admin will verify ownership before removing unlinked records.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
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
              child: Text(_isTa ? 'சமர்ப்பி' : 'Submit'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await widget.api.post(
          '/users/me/deletion-request',
          body: {
            'reason': reasonController.text.trim(),
            'includesUnlinkedRecords': includesUnlinked,
          },
        );
        if (mounted) {
          setState(() {
            _statusMessage = _isTa
                ? 'தரவு நீக்கக் கோரிக்கை சமர்ப்பிக்கப்பட்டது.'
                : 'Data deletion request submitted.';
          });
        }
      } catch (e) {
        if (mounted) setState(() => _statusMessage = e.toString());
      }
    }
    reasonController.dispose();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: _isTa ? 'சுயவிவரம்' : 'Your Profile',
                subtitle: _isTa
                    ? 'தொலைபேசி: ******${widget.user.phoneLast4}'
                    : 'Phone: ******${widget.user.phoneLast4}',
                trailing: const Icon(
                  Icons.person_outline,
                  color: AppColors.maroon,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: _isTa ? 'பெயர்' : 'Display name',
                        prefixIcon: const Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _isTa ? 'மொழி' : 'Language',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'en', label: Text('English')),
                        ButtonSegment(value: 'ta', label: Text('தமிழ்')),
                      ],
                      selected: {widget.language},
                      onSelectionChanged: (s) =>
                          widget.onLanguageChanged(s.first),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _isTa ? 'அளவீட்டு அலகு' : 'Measurement unit',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'in',
                          label: Text(
                            _isTa ? 'அங்குலம் (in)' : 'Inches (in)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment(
                          value: 'cm',
                          label: Text(
                            _isTa ? 'செ.மீ (cm)' : 'Centimetres (cm)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {_unit},
                      onSelectionChanged: (s) =>
                          setState(() => _unit = s.first),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 14),
                      StatusBadge(
                        label: _statusMessage!,
                        icon: Icons.info_outline,
                        color: AppColors.maroon,
                        backgroundColor: AppColors.maroonTint,
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _saving ? null : _saveProfile,
                      child: Text(
                        _saving
                            ? (_isTa ? 'சேமிக்கிறது...' : 'Saving...')
                            : (_isTa ? 'சேமி' : 'Save'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: _isTa ? 'கணக்கு மற்றும் தனியுரிமை' : 'Account & Privacy',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.user.isAdmin) ...[
                      OutlinedButton.icon(
                        onPressed: widget.onOpenAdminConsole,
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: Text(
                          _isTa ? 'நிர்வாகப் பலகம்' : 'Admin Console',
                        ),
                      ),
                    ] else ...[
                      OutlinedButton.icon(
                        onPressed: _openDeletionDialog,
                        icon: const Icon(Icons.delete_outline),
                        label: Text(
                          _isTa
                              ? 'தரவு நீக்கக் கோரிக்கை'
                              : 'Request data deletion',
                        ),
                      ),
                    ],
                    const StitchDivider(verticalPadding: 14),
                    TextButton.icon(
                      onPressed: widget.onSignOut,
                      icon: const Icon(
                        Icons.logout_outlined,
                        color: AppColors.error,
                      ),
                      label: Text(
                        _isTa ? 'வெளியேறு' : 'Sign out',
                        style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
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
    );
  }
}
