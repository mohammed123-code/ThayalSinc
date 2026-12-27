import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'customer_models.dart';

class MeasurementEntryScreen extends StatefulWidget {
  const MeasurementEntryScreen({
    super.key,
    required this.api,
    required this.customerId,
    required this.customerName,
    required this.language,
    required this.defaultUnit,
  });

  final ApiClient api;
  final String customerId;
  final String customerName;
  final String language;
  final String defaultUnit;

  @override
  State<MeasurementEntryScreen> createState() => _MeasurementEntryScreenState();
}

class _MeasurementEntryScreenState extends State<MeasurementEntryScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<TemplateModel> _templates = [];
  TemplateModel? _selectedTemplate;
  late String _unit;
  final Map<String, TextEditingController> _fieldControllers = {};
  final _notesController = TextEditingController();

  bool get _isTa => widget.language == 'ta';

  @override
  void initState() {
    super.initState();
    _unit = widget.defaultUnit == 'cm' ? 'cm' : 'in';
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await widget.api.get('/templates') as List<dynamic>;
      final list = raw
          .map((e) => TemplateModel.fromJson(e as Map<String, dynamic>))
          .toList();
      setState(() {
        _templates = list;
        if (list.isNotEmpty) {
          _selectTemplate(list.first);
        }
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectTemplate(TemplateModel tpl) {
    for (final c in _fieldControllers.values) {
      c.dispose();
    }
    _fieldControllers.clear();
    for (final f in tpl.fields) {
      _fieldControllers[f.fieldKey] = TextEditingController();
    }
    _selectedTemplate = tpl;
  }

  Future<void> _save() async {
    final tpl = _selectedTemplate;
    if (tpl == null) return;

    final values = <String, double>{};
    for (final f in tpl.fields) {
      final raw = _fieldControllers[f.fieldKey]?.text.trim() ?? '';
      if (raw.isEmpty) {
        if (f.isRequired) {
          setState(() {
            _error = _isTa
                ? '${f.label(true)} மதிப்பை உள்ளிடவும்.'
                : 'Please enter ${f.label(false)}.';
          });
          return;
        }
        continue;
      }
      final numVal = double.tryParse(raw);
      if (numVal == null || numVal <= 0) {
        setState(() {
          _error = _isTa
              ? '${f.label(true)} சரியான எண்ணாக இருக்க வேண்டும்.'
              : '${f.label(false)} must be a positive number.';
        });
        return;
      }
      values[f.fieldKey] = numVal;
    }

    if (values.isEmpty) {
      setState(() {
        _error = _isTa
            ? 'குறைந்தது ஒரு அளவையாவது உள்ளிடவும்.'
            : 'Enter at least one measurement.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.api.post(
        '/customers/${widget.customerId}/measurements',
        body: {
          'templateId': tpl.id,
          'unitUsed': _unit,
          'values': values,
          'notes': _notesController.text.trim(),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final c in _fieldControllers.values) {
      c.dispose();
    }
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${_isTa ? 'புதிய அளவு' : 'New Measurement'} — ${widget.customerName}',
        ),
      ),
      body: _loading
          ? LoadingStateView(message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...')
          : _error != null && _templates.isEmpty
              ? ErrorStateView(message: _error!, onRetry: _loadTemplates)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: _selectedTemplate?.id,
                              decoration: InputDecoration(
                                labelText: _isTa ? 'ஆடை வகை' : 'Garment type',
                              ),
                              items: _templates
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t.id,
                                      child: Text(t.name(_isTa)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (id) {
                                final match = _templates.firstWhere(
                                  (t) => t.id == id,
                                );
                                setState(() => _selectTemplate(match));
                              },
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _isTa ? 'அளவீட்டு அலகு' : 'Unit',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            SegmentedButton<String>(
                              segments: [
                                ButtonSegment(
                                  value: 'in',
                                  label: Text(
                                    _isTa ? 'அங்குலம் (in)' : 'Inches (in)',
                                  ),
                                ),
                                ButtonSegment(
                                  value: 'cm',
                                  label: Text(
                                    _isTa ? 'செ.மீ (cm)' : 'Centimetres (cm)',
                                  ),
                                ),
                              ],
                              selected: {_unit},
                              onSelectionChanged: (s) =>
                                  setState(() => _unit = s.first),
                            ),
                            const StitchDivider(verticalPadding: 16),
                            if (_selectedTemplate != null)
                              ..._selectedTemplate!.fields.map(
                                (f) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: TextField(
                                    controller: _fieldControllers[f.fieldKey],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: InputDecoration(
                                      labelText:
                                          '${f.label(_isTa)}${f.isRequired ? ' *' : ''} ($_unit)',
                                    ),
                                  ),
                                ),
                              ),
                            TextField(
                              controller: _notesController,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: _isTa
                                    ? 'குறிப்புகள் (விருப்பத்திற்குரியது)'
                                    : 'Notes (optional)',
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
                                    : (_isTa ? 'பதிவு செய்' : 'Save version'),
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
