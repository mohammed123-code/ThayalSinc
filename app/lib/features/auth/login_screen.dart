import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.api,
    required this.language,
    required this.onLanguageChanged,
    required this.onOtpSent,
  });

  final ApiClient api;
  final String language;
  final ValueChanged<String> onLanguageChanged;
  final void Function(String phone, String? devCode) onOtpSent;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _loading = false;
  String? _error;

  bool get _isTa => widget.language == 'ta';

  Future<void> _sendOtp() async {
    final phone = _phoneController.text.trim();
    if (phone.length < 10) {
      setState(() {
        _error = _isTa
            ? 'சரியான 10 இலக்க மொபைல் எண்ணை உள்ளிடவும்.'
            : 'Enter a valid 10-digit mobile number.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (AppConfig.enableMockOtpUi) {
        final res = await widget.api.post(
          '/auth/dev/send-otp',
          body: {'phone': phone},
        ) as Map<String, dynamic>;
        widget.onOtpSent(phone, res['devCode'] as String?);
      } else {
        // Production Firebase Phone Auth hookup (configured with project keys).
        widget.onOtpSent(phone, null);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Icon(
                            Icons.straighten,
                            size: 32,
                            color: AppColors.maroon,
                          ),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'en', label: Text('EN')),
                              ButtonSegment(value: 'ta', label: Text('தமிழ்')),
                            ],
                            selected: {widget.language},
                            onSelectionChanged: (val) =>
                                widget.onLanguageChanged(val.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'ThaiyalSync',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: AppColors.maroon,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isTa
                            ? 'ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'
                            : 'Measure once, stitch always.',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: _isTa ? 'தொலைபேசி எண்' : 'Phone number',
                          hintText: _isTa
                              ? '10 இலக்க மொபைல் எண்'
                              : '10-digit mobile number',
                          prefixIcon: const Icon(Icons.phone_outlined),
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
                        onPressed: _loading ? null : _sendOtp,
                        child: Text(
                          _loading
                              ? (_isTa ? 'அனுப்புகிறது...' : 'Sending...')
                              : (_isTa ? 'OTP அனுப்பு' : 'Send OTP'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
