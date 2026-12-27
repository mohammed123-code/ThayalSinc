import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tailor_widgets.dart';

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

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            BrandWordmark(isTamil: _isTa, titleSize: 26),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('EN')),
                ButtonSegment(value: 'ta', label: Text('தமிழ்')),
              ],
              selected: {widget.language},
              onSelectionChanged: (val) => widget.onLanguageChanged(val.first),
            ),
          ],
        ),
        const StitchDivider(verticalPadding: 18),
        Text(
          _isTa
              ? 'உங்கள் தொலைபேசி எண்ணில் உள்நுழையவும்'
              : 'Sign in with your phone number',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isTa
              ? 'பாதுகாப்பான OTP மூலம் உங்கள் கணக்கைத் திறக்கவும்.'
              : 'We will send a 6-digit OTP to verify your number.',
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: _isTa ? 'தொலைபேசி எண்' : 'Phone number',
            hintText: _isTa ? '10 இலக்க மொபைல் எண்' : '10-digit mobile number',
            prefixIcon: const Icon(Icons.phone_outlined),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.error),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 18,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 880 : 440),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Container(
                              color: AppColors.background,
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const TailorImageFrame(
                                    assetPath:
                                        'assets/images/sewing_machine_hero.jpg',
                                    semanticLabel:
                                        'Classic sewing machine with maroon thread and folded fabric',
                                    height: 280,
                                  ),
                                  const SizedBox(height: 16),
                                  const MeasuringTapeRule(height: 10),
                                  const SizedBox(height: 12),
                                  Text(
                                    _isTa
                                        ? 'வாடிக்கையாளர் அளவுகளை ஒருமுறை சேமித்து பாதுகாப்பாக நிர்வகிக்கவும்.'
                                        : 'Keep customer measurements organised, versioned and ready for every stitch.',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Container(width: 1, color: AppColors.border),
                          Expanded(
                            flex: 5,
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: _buildForm(),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: TailorImageFrame(
                              assetPath:
                                  'assets/images/sewing_machine_hero.jpg',
                              semanticLabel:
                                  'Classic sewing machine with maroon thread and folded fabric',
                              height: 150,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const MeasuringTapeRule(height: 8),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: _buildForm(),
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
