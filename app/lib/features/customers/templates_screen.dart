import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'customer_models.dart';

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({
    super.key,
    required this.api,
    required this.language,
  });

  final ApiClient api;
  final String language;

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  bool _loading = true;
  String? _error;
  List<TemplateModel> _templates = [];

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
      final raw = await widget.api.get('/templates') as List<dynamic>;
      setState(() {
        _templates = raw
            .map((e) => TemplateModel.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateDialog() async {
    final nameEnCtrl = TextEditingController();
    final nameTaCtrl = TextEditingController();
    final fieldsCtrl = TextEditingController(text: 'Chest, Waist, Length');

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_isTa ? 'புதிய வார்ப்புரு' : 'New Custom Template'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameEnCtrl,
              decoration: const InputDecoration(labelText: 'Template Name (EN)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameTaCtrl,
              decoration:
                  const InputDecoration(labelText: 'Template Name (Tamil)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: fieldsCtrl,
              decoration: InputDecoration(
                labelText: _isTa
                    ? 'அளவு புலங்கள் (காமாவால் பிரிக்கவும்)'
                    : 'Fields (comma-separated)',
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
            child: Text(_isTa ? 'சேமி' : 'Create'),
          ),
        ],
      ),
    );

    if (save == true && nameEnCtrl.text.trim().isNotEmpty) {
      final fields = fieldsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      if (fields.isNotEmpty) {
        try {
          await widget.api.post(
            '/templates',
            body: {
              'nameEn': nameEnCtrl.text.trim(),
              'nameTa': nameTaCtrl.text.trim().isNotEmpty
                  ? nameTaCtrl.text.trim()
                  : nameEnCtrl.text.trim(),
              'fields': fields.asMap().entries.map((entry) {
                final key = entry.value
                    .toLowerCase()
                    .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
                return {
                  'fieldKey': key.isEmpty ? 'field_${entry.key}' : key,
                  'labelEn': entry.value,
                  'labelTa': entry.value,
                  'sortOrder': entry.key,
                };
              }).toList(),
            },
          );
          await _load();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e.toString())),
            );
          }
        }
      }
    }

    nameEnCtrl.dispose();
    nameTaCtrl.dispose();
    fieldsCtrl.dispose();
  }

  Future<void> _openEditDialog(TemplateModel tpl) async {
    final nameEnCtrl = TextEditingController(text: tpl.nameEn);
    final nameTaCtrl = TextEditingController(text: tpl.nameTa);
    final fieldsCtrl = TextEditingController(
      text: tpl.fields.map((f) => f.labelEn).join(', '),
    );

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_isTa ? 'வார்ப்புருவைத் திருத்து' : 'Edit Custom Template'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameEnCtrl,
              decoration:
                  const InputDecoration(labelText: 'Template Name (EN)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameTaCtrl,
              decoration:
                  const InputDecoration(labelText: 'Template Name (Tamil)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: fieldsCtrl,
              decoration: InputDecoration(
                labelText: _isTa
                    ? 'அளவு புலங்கள் (காமாவால் பிரிக்கவும்)'
                    : 'Fields (comma-separated)',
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
            child: Text(_isTa ? 'சேமி' : 'Save'),
          ),
        ],
      ),
    );

    if (save == true && nameEnCtrl.text.trim().isNotEmpty) {
      final fields = fieldsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      if (fields.isNotEmpty) {
        try {
          await widget.api.patch(
            '/templates/${tpl.id}',
            body: {
              'nameEn': nameEnCtrl.text.trim(),
              'nameTa': nameTaCtrl.text.trim().isNotEmpty
                  ? nameTaCtrl.text.trim()
                  : nameEnCtrl.text.trim(),
              'fields': fields.asMap().entries.map((entry) {
                final key = entry.value
                    .toLowerCase()
                    .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
                return {
                  'fieldKey': key.isEmpty ? 'field_${entry.key}' : key,
                  'labelEn': entry.value,
                  'labelTa': entry.value,
                  'sortOrder': entry.key,
                };
              }).toList(),
            },
          );
          await _load();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e.toString())),
            );
          }
        }
      }
    }

    nameEnCtrl.dispose();
    nameTaCtrl.dispose();
    fieldsCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isTa ? 'அளவு வார்ப்புருக்கள்' : 'Garment Templates'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _openCreateDialog,
          ),
        ],
      ),
      body: _loading
          ? LoadingStateView(message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...')
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: _templates.length,
                  itemBuilder: (context, index) {
                    final tpl = _templates[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SectionCard(
                            title: tpl.name(_isTa),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                StatusBadge(
                                  label: tpl.isSystem
                                      ? (_isTa ? 'நிலையானது' : 'Standard')
                                      : (_isTa ? 'தனிப்பயன்' : 'Custom'),
                                  icon: tpl.isSystem
                                      ? Icons.verified_outlined
                                      : Icons.tune_outlined,
                                  color: tpl.isSystem
                                      ? AppColors.textSecondary
                                      : AppColors.maroon,
                                ),
                                if (!tpl.isSystem) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    tooltip: _isTa ? 'திருத்து' : 'Edit',
                                    onPressed: () => _openEditDialog(tpl),
                                  ),
                                ],
                              ],
                            ),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: tpl.fields
                                  .map(
                                    (f) => StatusBadge(
                                      label: f.label(_isTa),
                                      icon: Icons.straighten_outlined,
                                    ),
                                  )
                                  .toList(),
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
