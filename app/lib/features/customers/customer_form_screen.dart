import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'customer_models.dart';

class CustomerFormScreen extends StatefulWidget {
  const CustomerFormScreen({
    super.key,
    required this.api,
    required this.language,
    this.existing,
    this.familyPrimaryCustomerId,
  });

  final ApiClient api;
  final String language;
  final CustomerModel? existing;
  final String? familyPrimaryCustomerId;

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _relationshipController;
  late final TextEditingController _notesController;
  late final TextEditingController _recheckMonthsController;
  bool _hasSmartphone = false;
  bool _saving = false;
  String? _error;

  bool get _isTa => widget.language == 'ta';
  bool get _isFamilyAdd => widget.familyPrimaryCustomerId != null;
  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _phoneController = TextEditingController(text: e?.phone ?? '');
    _relationshipController = TextEditingController(
      text: e?.relationship ?? (_isFamilyAdd ? '' : 'Self'),
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
    _recheckMonthsController = TextEditingController(
      text: '${e?.measurementRecheckMonths ?? 6}',
    );
    _hasSmartphone = e?.hasSmartphone ?? false;
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _error = _isTa ? 'பெயரை உள்ளிடவும்.' : 'Enter customer name.';
      });
      return;
    }

    final months = int.tryParse(_recheckMonthsController.text.trim()) ?? 6;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      if (_isFamilyAdd) {
        await widget.api.post(
          '/customers/${widget.familyPrimaryCustomerId}/family',
          body: {
            'name': name,
            'relationship': _relationshipController.text.trim(),
            'hasSmartphone': _hasSmartphone,
            'notes': _notesController.text.trim(),
            'measurementRecheckMonths': months,
          },
        );
      } else if (_isEdit) {
        await widget.api.patch(
          '/customers/${widget.existing!.id}',
          body: {
            'name': name,
            'phone': _phoneController.text.trim(),
            'relationship': _relationshipController.text.trim(),
            'hasSmartphone': _hasSmartphone,
            'notes': _notesController.text.trim(),
            'measurementRecheckMonths': months,
          },
        );
      } else {
        await widget.api.post(
          '/customers',
          body: {
            'name': name,
            'phone': _phoneController.text.trim(),
            'relationship': _relationshipController.text.trim(),
            'hasSmartphone': _hasSmartphone,
            'notes': _notesController.text.trim(),
            'measurementRecheckMonths': months,
          },
        );
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _relationshipController.dispose();
    _notesController.dispose();
    _recheckMonthsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = _isFamilyAdd
        ? (_isTa ? 'குடும்ப உறுப்பினரைச் சேர்' : 'Add Family Member')
        : _isEdit
            ? (_isTa ? 'வாடிக்கையாளரைத் திருத்து' : 'Edit Customer')
            : (_isTa ? 'புதிய வாடிக்கையாளர்' : 'New Customer');

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: _isTa ? 'பெயர்' : 'Name',
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  if (!_isFamilyAdd) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: _isTa ? 'தொலைபேசி எண்' : 'Phone number',
                        prefixIcon: const Icon(Icons.phone_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _relationshipController,
                    decoration: InputDecoration(
                      labelText: _isTa
                          ? 'உறவு (எ.கா. மகள், கணவர்)'
                          : 'Relationship (e.g. Self, Spouse, Daughter)',
                      prefixIcon: const Icon(Icons.family_restroom_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _recheckMonthsController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _isTa
                          ? 'அளவு மறுசரிபார்ப்பு இடைவெளி (மாதங்கள்)'
                          : 'Measurement re-check reminder (months)',
                      prefixIcon: const Icon(Icons.schedule_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _hasSmartphone,
                    activeThumbColor: AppColors.maroon,
                    onChanged: (v) => setState(() => _hasSmartphone = v),
                    title: Text(
                      _isTa
                          ? 'வாடிக்கையாளரிடம் ஸ்மார்ட்போன் உள்ளது'
                          : 'Customer has a smartphone',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: _isTa
                          ? 'குறிப்புகள் (விருப்பத்திற்குரியது)'
                          : 'Notes (optional)',
                      prefixIcon: const Icon(Icons.notes_outlined),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? (_isTa ? 'சேமிக்கிறது...' : 'Saving...')
                          : (_isTa ? 'சேமி' : 'Save'),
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
