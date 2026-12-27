import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/models/user_model.dart';
import 'core/network/api_client.dart';
import 'core/storage/session_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/responsive_shell.dart';
import 'core/widgets/state_views.dart';
import 'features/admin/admin_console_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';

class ThaiyalSyncApp extends StatefulWidget {
  const ThaiyalSyncApp({super.key});

  @override
  State<ThaiyalSyncApp> createState() => _ThaiyalSyncAppState();
}

class _ThaiyalSyncAppState extends State<ThaiyalSyncApp> {
  final _storage = SessionStorage();
  final _api = ApiClient();

  bool _initializing = true;
  String _language = 'en';
  UserModel? _user;
  String? _pendingPhone;
  String? _pendingDevCode;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final lang = await _storage.getLanguage();
    final token = await _storage.getToken();
    _language = lang;

    if (token != null && token.isNotEmpty) {
      _api.setToken(token);
      try {
        final me = await _api.get('/users/me') as Map<String, dynamic>;
        _user = UserModel.fromJson(me);
      } catch (_) {
        await _storage.clearToken();
        _api.setToken(null);
      }
    }

    if (mounted) setState(() => _initializing = false);
  }

  void _setLanguage(String lang) {
    setState(() => _language = lang);
    _storage.saveLanguage(lang);
  }

  Future<void> _signOut() async {
    await _storage.clearToken();
    _api.setToken(null);
    setState(() {
      _user = null;
      _pendingPhone = null;
      _pendingDevCode = null;
      _tabIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isTa = _language == 'ta';

    return MaterialApp(
      title: 'ThaiyalSync',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      locale: Locale(_language),
      supportedLocales: const [Locale('en'), Locale('ta')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) {
          if (_initializing) {
            return const Scaffold(body: LoadingStateView());
          }

          if (_user == null) {
            if (_pendingPhone != null) {
              return OtpScreen(
                api: _api,
                language: _language,
                phone: _pendingPhone!,
                devCode: _pendingDevCode,
                onBack: () => setState(() {
                  _pendingPhone = null;
                  _pendingDevCode = null;
                }),
                onVerified: (token, user) async {
                  await _storage.saveToken(token);
                  _api.setToken(token);
                  setState(() {
                    _user = user;
                    _pendingPhone = null;
                    _pendingDevCode = null;
                  });
                },
              );
            }
            return LoginScreen(
              api: _api,
              language: _language,
              onLanguageChanged: _setLanguage,
              onOtpSent: (phone, devCode) => setState(() {
                _pendingPhone = phone;
                _pendingDevCode = devCode;
              }),
            );
          }

          if (_user!.needsRoleSelection) {
            return RoleSelectionScreen(
              api: _api,
              language: _language,
              onRolesSaved: (updated) => setState(() => _user = updated),
            );
          }

          final destinations = [
            NavDestinationItem(
              label: isTa ? 'முகப்பு' : 'Home',
              icon: Icons.home_outlined,
              selectedIcon: Icons.home,
            ),
            NavDestinationItem(
              label: isTa ? 'வாடிக்கையாளர்கள்' : 'Customers',
              icon: Icons.people_outline,
              selectedIcon: Icons.people,
            ),
            NavDestinationItem(
              label: isTa ? 'ஆர்டர்கள்' : 'Orders',
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long,
            ),
            NavDestinationItem(
              label: isTa ? 'இயந்திரங்கள்' : 'Machines',
              icon: Icons.precision_manufacturing_outlined,
              selectedIcon: Icons.precision_manufacturing,
            ),
            NavDestinationItem(
              label: isTa ? 'சுயவிவரம்' : 'Profile',
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
            ),
          ];

          final body = switch (_tabIndex) {
            0 => HomeScreen(user: _user!, language: _language),
            1 => EmptyStateView(
                icon: Icons.people_outline,
                title: isTa ? 'வாடிக்கையாளர்கள் (கட்டம் 2)' : 'Customers (Phase 2)',
                subtitle: isTa
                    ? 'கட்டம் 2-ல் வாடிக்கையாளர்கள் மற்றும் அளவுகள் சேர்க்கப்படும்.'
                    : 'Customer records and versioned measurements arrive in Phase 2.',
              ),
            2 => EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: isTa ? 'ஆர்டர்கள் (கட்டம் 3)' : 'Orders (Phase 3)',
                subtitle: isTa
                    ? 'கட்டம் 3-ல் ஆர்டர்கள் சேர்க்கப்படும்.'
                    : 'Order tracking, photos and payments arrive in Phase 3.',
              ),
            3 => EmptyStateView(
                icon: Icons.precision_manufacturing_outlined,
                title: isTa ? 'இயந்திரங்கள் (கட்டம் 6)' : 'Machines (Phase 6)',
                subtitle: isTa
                    ? 'கட்டம் 6-ல் இயந்திர சேவை சேர்க்கப்படும்.'
                    : 'My machines and service providers arrive in Phase 6.',
              ),
            _ => ProfileScreen(
                api: _api,
                user: _user!,
                language: _language,
                onLanguageChanged: _setLanguage,
                onUserUpdated: (u) => setState(() => _user = u),
                onSignOut: _signOut,
                onOpenAdminConsole: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AdminConsoleScreen(
                        api: _api,
                        language: _language,
                      ),
                    ),
                  );
                },
              ),
          };

          return ResponsiveShell(
            selectedIndex: _tabIndex,
            onSelect: (index) => setState(() => _tabIndex = index),
            destinations: destinations,
            title: destinations[_tabIndex].label,
            body: body,
          );
        },
      ),
    );
  }
}
