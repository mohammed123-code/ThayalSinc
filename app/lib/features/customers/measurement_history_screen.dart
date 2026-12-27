import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import 'customer_models.dart';

class MeasurementHistoryScreen extends StatefulWidget {
  const MeasurementHistoryScreen({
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
  State<MeasurementHistoryScreen> createState() =>
      _MeasurementHistoryScreenState();
}

class _MeasurementHistoryScreenState extends State<MeasurementHistoryScreen> {
  bool _loading = true;
  String? _error;
  late String _displayUnit;
  List<MeasurementModel> _versions = [];

  bool get _isTa => widget.language == 'ta';

  @override
  void initState() {
    super.initState();
    _displayUnit = widget.defaultUnit == 'cm' ? 'cm' : 'in';
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await widget.api.get(
        '/customers/${widget.customerId}/measurements/history?unit=$_displayUnit',
      ) as List<dynamic>;
      setState(() {
        _versions = raw
            .map((e) => MeasurementModel.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${_isTa ? 'அளவு வரலாறு' : 'Measurement History'} — ${widget.customerName}',
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'in',
                  label: Text(_isTa ? 'அங்குலம் (in)' : 'Inches (in)'),
                ),
                ButtonSegment(
                  value: 'cm',
                  label: Text(_isTa ? 'செ.மீ (cm)' : 'Centimetres (cm)'),
                ),
              ],
              selected: {_displayUnit},
              onSelectionChanged: (s) {
                setState(() => _displayUnit = s.first);
                _load();
              },
            ),
          ),
          const Divider(),
          Expanded(
            child: _loading
                ? LoadingStateView(
                    message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...',
                  )
                : _error != null
                    ? ErrorStateView(message: _error!, onRetry: _load)
                    : _versions.isEmpty
                        ? EmptyStateView(
                            icon: Icons.history_outlined,
                            title: _isTa
                                ? 'வரலாறு இல்லை'
                                : 'No measurement versions yet',
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(20),
                            itemCount: _versions.length,
                            itemBuilder: (context, index) {
                              final m = _versions[index];
                              final dateStr = m.takenAt
                                  .toLocal()
                                  .toString()
                                  .split(' ')
                                  .first;
                              return Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 720),
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: SectionCard(
                                      title:
                                          '${m.templateName(_isTa)} — v${m.versionNumber}',
                                      subtitle: dateStr,
                                      trailing: m.isRecheckDue
                                          ? StatusBadge(
                                              label: _isTa
                                                  ? 'மறுசரிபார்ப்பு'
                                                  : 'Re-check due',
                                              icon: Icons.schedule_outlined,
                                              color: AppColors.warning,
                                            )
                                          : null,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 14,
                                            runSpacing: 8,
                                            children: m.snapshotFields
                                                .where((f) => m.values
                                                    .containsKey(f.fieldKey))
                                                .map((f) {
                                              return Text(
                                                '${f.label(_isTa)}: ${m.values[f.fieldKey]} ${m.unitUsed}',
                                              );
                                            }).toList(),
                                          ),
                                          if (m.notes != null &&
                                              m.notes!.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              m.notes!,
                                              style: const TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
