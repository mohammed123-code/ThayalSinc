import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/tailor_widgets.dart';
import '../customers/customer_models.dart';
import 'order_draft_storage.dart';
import 'order_models.dart';

class OrderFormScreen extends StatefulWidget {
  const OrderFormScreen({
    super.key,
    required this.api,
    required this.language,
    this.initialCustomerId,
    this.initialCustomerName,
  });

  final ApiClient api;
  final String language;
  final String? initialCustomerId;
  final String? initialCustomerName;

  @override
  State<OrderFormScreen> createState() => _OrderFormScreenState();
}

class _OrderFormScreenState extends State<OrderFormScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _error;

  List<CustomerModel> _customers = [];
  String? _selectedCustomerId;
  List<MeasurementModel> _measurements = [];
  String? _selectedMeasurementId;

  final _garmentController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  final _advanceController = TextEditingController(text: '0');
  final _notesController = TextEditingController();
  final _draftStorage = OrderDraftStorage();
  late final String _clientDraftId;
  PaymentMethod _advanceMethod = PaymentMethod.cash;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 3));

  bool get _isTa => widget.language == 'ta';

  @override
  void initState() {
    super.initState();
    _clientDraftId = 'draft-${DateTime.now().microsecondsSinceEpoch}';
    _selectedCustomerId = widget.initialCustomerId;
    _init();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (widget.initialCustomerId == null) {
        final raw = await widget.api.get('/customers?archived=false') as List<dynamic>;
        _customers = raw
            .map((e) => CustomerModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (_customers.isNotEmpty) {
          _selectedCustomerId = _customers.first.id;
        }
      }
      if (_selectedCustomerId != null) {
        await _loadMeasurements(_selectedCustomerId!);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMeasurements(String customerId) async {
    try {
      final raw = await widget.api.get('/customers/$customerId/measurements')
          as List<dynamic>;
      final list = raw
          .map((e) => MeasurementModel.fromJson(e as Map<String, dynamic>))
          .toList();
      setState(() {
        _measurements = list;
        _selectedMeasurementId = list.isNotEmpty ? list.first.id : null;
        if (list.isNotEmpty && _garmentController.text.trim().isEmpty) {
          _garmentController.text = list.first.templateNameEn;
        }
      });
    } catch (_) {
      setState(() {
        _measurements = [];
        _selectedMeasurementId = null;
      });
    }
  }

  int? _parseRupeesToPaise(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed < 0) return null;
    return (parsed * 100).round();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

    OfflineOrderDraft? _buildDraftIfValid() {
    if (_selectedCustomerId == null) {
      setState(() {
        _error = _isTa ? 'வாடிக்கையாளரைத் தேர்ந்தெடுக்கவும்.' : 'Select a customer.';
      });
      return null;
    }
    final garment = _garmentController.text.trim();
    if (garment.isEmpty) {
      setState(() {
        _error = _isTa ? 'ஆடை வகையை உள்ளிடவும்.' : 'Enter garment type.';
      });
      return null;
    }
    final qty = int.tryParse(_quantityController.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() {
        _error = _isTa ? 'சரியான எண்ணிக்கையை உள்ளிடவும்.' : 'Enter a valid quantity.';
      });
      return null;
    }
    final pricePaise = _parseRupeesToPaise(_priceController.text);
    if (pricePaise == null || pricePaise <= 0) {
      setState(() {
        _error = _isTa ? 'சரியான விலையை உள்ளிடவும்.' : 'Enter a valid price.';
      });
      return null;
    }
    final advancePaise = _parseRupeesToPaise(_advanceController.text);
    if (advancePaise == null || advancePaise > pricePaise) {
      setState(() {
        _error = _isTa
            ? 'முன்பணம் விலையை விட அதிகமாக இருக்கக்கூடாது.'
            : 'Advance cannot exceed total price.';
      });
      return null;
    }

    final custName = widget.initialCustomerName ??
        _customers
            .where((c) => c.id == _selectedCustomerId)
            .map((c) => c.name)
            .firstOrNull ??
        '';

    return OfflineOrderDraft(
      clientDraftId: _clientDraftId,
      customerId: _selectedCustomerId!,
      customerName: custName,
      measurementId: _selectedMeasurementId,
      garmentType: garment,
      quantity: qty,
      notes: _notesController.text.trim(),
      dueDateIso: DateTime.utc(
        _dueDate.year,
        _dueDate.month,
        _dueDate.day,
        12,
      ).toIso8601String(),
      pricePaise: pricePaise,
      advancePaise: advancePaise,
      advanceMethod: _advanceMethod.apiValue,
      createdAtIso: DateTime.now().toIso8601String(),
    );
  }

  Future<void> _saveOfflineDraft() async {
    final draft = _buildDraftIfValid();
    if (draft == null) return;
    await _draftStorage.saveDraft(draft);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isTa
                ? 'ஆஃப்லைன் வரைவு சேமிக்கப்பட்டது.'
                : 'Saved as offline draft.',
          ),
        ),
      );
      Navigator.pop(context, true);
    }
  }

  Future<void> _save() async {
    final draft = _buildDraftIfValid();
    if (draft == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.api.post('/orders', body: draft.toApiPayload());
      await _draftStorage.removeDraft(draft.clientDraftId);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.toString());
    } catch (_) {
      // Network/offline failure: persist draft locally so retry never duplicates.
      await _draftStorage.saveDraft(draft);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isTa
                  ? 'இணைப்பு இல்லை. ஆஃப்லைன் வரைவாக சேமிக்கப்பட்டது.'
                  : 'Offline — saved as draft for retry.',
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _garmentController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    _advanceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dueDateStr = _dueDate.toLocal().toString().split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isTa ? 'புதிய ஆர்டர்' : 'New Order'),
      ),
      body: _loading
          ? LoadingStateView(message: _isTa ? 'ஏற்றுகிறது...' : 'Loading...')
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.initialCustomerId != null)
                          StatusBadge(
                            label:
                                '${_isTa ? 'வாடிக்கையாளர்' : 'Customer'}: ${widget.initialCustomerName ?? ''}',
                            icon: Icons.person_outline,
                            color: AppColors.maroon,
                            backgroundColor: AppColors.maroonTint,
                          )
                        else
                          DropdownButtonFormField<String>(
                            initialValue: _selectedCustomerId,
                            decoration: InputDecoration(
                              labelText: _isTa ? 'வாடிக்கையாளர்' : 'Customer',
                            ),
                            items: _customers
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text('${c.name} (${c.phone})'),
                                  ),
                                )
                                .toList(),
                            onChanged: (id) {
                              if (id == null) return;
                              setState(() => _selectedCustomerId = id);
                              _loadMeasurements(id);
                            },
                          ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String?>(
                          initialValue: _selectedMeasurementId,
                          decoration: InputDecoration(
                            labelText: _isTa
                                ? 'அளவு பதிப்பு'
                                : 'Measurement version',
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                _isTa ? 'அளவு இணைக்க வேண்டாம்' : 'None',
                              ),
                            ),
                            ..._measurements.map(
                              (m) => DropdownMenuItem<String?>(
                                value: m.id,
                                child: Text(
                                  '${m.templateName(_isTa)} (v${m.versionNumber})',
                                ),
                              ),
                            ),
                          ],
                          onChanged: (id) {
                            setState(() => _selectedMeasurementId = id);
                            if (id != null) {
                              final m = _measurements.firstWhere((e) => e.id == id);
                              _garmentController.text = m.templateName(_isTa);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _garmentController,
                          decoration: InputDecoration(
                            labelText: _isTa ? 'ஆடை வகை' : 'Garment type',
                            prefixIcon: const Icon(Icons.checkroom_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _quantityController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: _isTa ? 'எண்ணிக்கை' : 'Quantity',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickDueDate,
                                icon: const Icon(Icons.calendar_today_outlined),
                                label: Text(
                                  '${_isTa ? 'தேதி' : 'Due'}: $dueDateStr',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const StitchDivider(verticalPadding: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _priceController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: _isTa ? 'மொத்த விலை (₹)' : 'Price (₹)',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _advanceController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: _isTa ? 'முன்பணம் (₹)' : 'Advance (₹)',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<PaymentMethod>(
                          initialValue: _advanceMethod,
                          decoration: InputDecoration(
                            labelText: _isTa
                                ? 'முன்பணம் முறை'
                                : 'Advance payment method',
                          ),
                          items: PaymentMethod.values
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(m.label(_isTa)),
                                ),
                              )
                              .toList(),
                          onChanged: (m) {
                            if (m != null) setState(() => _advanceMethod = m);
                          },
                        ),
                        const SizedBox(height: 14),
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
                                : (_isTa ? 'ஆர்டர் உருவாக்கு' : 'Create Order'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _saveOfflineDraft,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(
                            _isTa ? 'வரைவாக சேமி' : 'Save Offline Draft',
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
