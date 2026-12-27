import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';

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
      final roles = await widget.api.get('/admin/role-requests') as List<dynamic>;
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
          title: const Text('Complete deletion request'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Resolution notes (required)',
                ),
              ),
              if (includesUnlinked) ...[
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: verified,
                  activeColor: AppColors.maroon,
                  onChanged: (v) => setDialogState(() => verified = v ?? false),
                  title: const Text(
                    'I verified ownership of the unlinked records',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Complete'),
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
      appBar: AppBar(title: const Text('Admin Console')),
      body: _loading
          ? const LoadingStateView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Text(
                        'Pending Role Requests',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_roleRequests.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No pending role requests.'),
                          ),
                        )
                      else
                        ..._roleRequests.map((req) {
                          final user = req['user'] as Map<String, dynamic>?;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text(
                                '${req['role']} — ******${user?['phoneLast4'] ?? '0000'}',
                              ),
                              subtitle: Text(user?['displayName'] ?? ''),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () => _resolveRole(
                                      req['id'] as String,
                                      'REJECT',
                                    ),
                                    child: const Text('Reject'),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    onPressed: () => _resolveRole(
                                      req['id'] as String,
                                      'APPROVE',
                                    ),
                                    child: const Text('Approve'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 24),
                      const Text(
                        'Data Deletion Requests',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_deletionRequests.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No deletion requests.'),
                          ),
                        )
                      else
                        ..._deletionRequests.map((req) {
                          final status = req['status'] as String? ?? 'PENDING';
                          final open =
                              status == 'PENDING' || status == 'IN_REVIEW';
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text('Status: $status'),
                              subtitle: Text(
                                (req['reason'] as String?)?.isNotEmpty == true
                                    ? req['reason'] as String
                                    : 'No reason provided',
                              ),
                              trailing: open
                                  ? FilledButton(
                                      onPressed: () => _completeDeletion(req),
                                      child: const Text('Complete'),
                                    )
                                  : null,
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}
