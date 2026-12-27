import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';

class AdminConsoleScreen extends StatefulWidget {
  const AdminConsoleScreen({
    super.key,
    required this.api,
    required this.language,
  });

  final ApiClient api;
  final String language;

  @override
  State<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends State<AdminConsoleScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _roleRequests = [];
  List<Map<String, dynamic>> _deletionRequests = [];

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
      final roles =
          await widget.api.get('/admin/role-requests') as List<dynamic>;
      final deletions =
          await widget.api.get('/admin/deletion-requests') as List<dynamic>;
      setState(() {
        _roleRequests = roles.cast<Map<String, dynamic>>();
        _deletionRequests = deletions.cast<Map<String, dynamic>>();
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolveRole(String id, String decision) async {
    try {
      await widget.api.patch(
        '/admin/role-requests/$id',
        body: {'decision': decision},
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

  Future<void> _completeDeletion(Map<String, dynamic> req) async {
    final notesController = TextEditingController();
    final includesUnlinked = req['includesUnlinkedRecords'] == true;
    bool verified = false;

    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            _isTa ? 'நீக்கக் கோரிக்கையை முடிக்கவும்' : 'Complete deletion request',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _isTa
                      ? 'தீர்வுக் குறிப்புகள் (கட்டாயம்)'
                      : 'Resolution notes (required)',
                ),
              ),
              if (includesUnlinked) ...[
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: verified,
                  activeColor: AppColors.maroon,
                  onChanged: (v) => setDialogState(() => verified = v ?? false),
                  title: Text(
                    _isTa
                        ? 'இணைக்கப்படாத பதிவுகளின் உரிமையைச் சரிபார்த்தேன்'
                        : 'I verified ownership of the unlinked records',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_isTa ? 'ரத்துசெய்' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_isTa ? 'முடிக்கவும்' : 'Complete'),
            ),
          ],
        ),
      ),
    );

    if (submit == true) {
      try {
        await widget.api.patch(
          '/admin/deletion-requests/${req['id']}',
          body: {
            'status': 'COMPLETED',
            'resolutionNotes': notesController.text.trim(),
            if (includesUnlinked) 'unlinkedOwnershipVerified': verified,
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
    notesController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isTa ? 'நிர்வாகப் பலகம்' : 'Admin Console'),
      ),
      body: _loading
          ? const LoadingStateView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const MeasuringTapeRule(height: 8),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa
                                  ? 'நிலுவையிலுள்ள பொறுப்புக் கோரிக்கைகள்'
                                  : 'Pending Role Requests',
                              trailing: const Icon(
                                Icons.build_outlined,
                                color: AppColors.maroon,
                              ),
                              child: _roleRequests.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Text(
                                        _isTa
                                            ? 'நிலுவையிலுள்ள கோரிக்கைகள் இல்லை.'
                                            : 'No pending role requests.',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      children: _roleRequests.map((req) {
                                        final user = req['user']
                                            as Map<String, dynamic>?;
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: AppColors.background,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: AppColors.border,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${req['role']} — ******${user?['phoneLast4'] ?? '0000'}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                if ((user?['displayName']
                                                            as String?)
                                                        ?.isNotEmpty ==
                                                    true) ...[
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    user!['displayName']
                                                        as String,
                                                    style: const TextStyle(
                                                      color: AppColors
                                                          .textSecondary,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(height: 12),
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  children: [
                                                    SizedBox(
                                                      width: 130,
                                                      child: OutlinedButton(
                                                        onPressed: () =>
                                                            _resolveRole(
                                                          req['id'] as String,
                                                          'REJECT',
                                                        ),
                                                        child: Text(
                                                          _isTa
                                                              ? 'நிராகரி'
                                                              : 'Reject',
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 130,
                                                      child: FilledButton(
                                                        onPressed: () =>
                                                            _resolveRole(
                                                          req['id'] as String,
                                                          'APPROVE',
                                                        ),
                                                        child: Text(
                                                          _isTa
                                                              ? 'ஒப்புதல்'
                                                              : 'Approve',
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            const SizedBox(height: 16),
                            SectionCard(
                              title: _isTa
                                  ? 'தரவு நீக்கக் கோரிக்கைகள்'
                                  : 'Data Deletion Requests',
                              trailing: const Icon(
                                Icons.delete_outline,
                                color: AppColors.maroon,
                              ),
                              child: _deletionRequests.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Text(
                                        _isTa
                                            ? 'தரவு நீக்கக் கோரிக்கைகள் இல்லை.'
                                            : 'No deletion requests.',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      children: _deletionRequests.map((req) {
                                        final status = req['status'] as String? ??
                                            'PENDING';
                                        final open = status == 'PENDING' ||
                                            status == 'IN_REVIEW';
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: AppColors.background,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: AppColors.border,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                StatusBadge(
                                                  label: status,
                                                  icon: open
                                                      ? Icons
                                                          .hourglass_empty_outlined
                                                      : Icons
                                                          .check_circle_outline,
                                                  color: open
                                                      ? AppColors.warning
                                                      : AppColors.success,
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  (req['reason'] as String?)
                                                              ?.isNotEmpty ==
                                                          true
                                                      ? req['reason'] as String
                                                      : (_isTa
                                                          ? 'காரணம் குறிப்பிடப்படவில்லை'
                                                          : 'No reason provided'),
                                                  style: const TextStyle(
                                                    color: AppColors
                                                        .textSecondary,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                if (open) ...[
                                                  const SizedBox(height: 12),
                                                  SizedBox(
                                                    width: 160,
                                                    child: FilledButton(
                                                      onPressed: () =>
                                                          _completeDeletion(
                                                        req,
                                                      ),
                                                      child: Text(
                                                        _isTa
                                                            ? 'முடிக்கவும்'
                                                            : 'Complete',
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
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
