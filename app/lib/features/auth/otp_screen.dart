import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/models/user_model.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tailor_widgets.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.api,
    required this.language,
    required this.phone,
    this.devCode,
    required this.onVerified,
    required this.onBack,
  });

  final ApiClient api;
  final String language;
  final String phone;
  final String? devCode;
  final void Function(String token, UserModel user) onVerified;
  final VoidCallback onBack;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _codeController = TextEditingController();
  bool _loading = false;
  String? _error;

  bool get _isTa => widget.language == 'ta';

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() {
        _error = _isTa
            ? '6 இலக்க OTP குறியீட்டை உள்ளிடவும்.'
            : 'Enter the 6-digit OTP code.';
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
          '/auth/dev/verify-otp',
          body: {'phone': widget.phone, 'code': code},
        ) as Map<String, dynamic>;
        final token = res['token'] as String;
        final user = UserModel.fromJson(res['user'] as Map<String, dynamic>);
        widget.onVerified(token, user);
      } else {
        throw ApiException(
          400,
          'Firebase Phone Auth SDK integration is required in production mode.',
        );
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: widget.onBack),
        title: Text(_isTa ? 'OTP சரிபார்' : 'Verify OTP'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SectionCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BrandWordmark(isTamil: _isTa, titleSize: 22),
                    const MeasuringTapeRule(height: 12),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Icon(
                          Icons.sms_outlined,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _isTa
                                ? 'அனுப்பப்பட்ட எண்: ${widget.phone}'
                                : 'Code sent to ${widget.phone}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.devCode != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.maroonTint,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline,
                              size: 18,
                              color: AppColors.maroon,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Dev mock OTP: ${widget.devCode}',
                                style: const TextStyle(
                                  color: AppColors.maroonDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const StitchDivider(verticalPadding: 16),
                    TextField(
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText:
                            _isTa ? '6 இலக்க OTP குறியீடு' : '6-digit OTP code',
                        prefixIcon: const Icon(Icons.lock_outline),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loading ? null : _verify,
                      child: Text(
                        _loading
                            ? (_isTa ? 'சரிபார்க்கிறது...' : 'Verifying...')
                            : (_isTa ? 'சரிபார்' : 'Verify OTP'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
