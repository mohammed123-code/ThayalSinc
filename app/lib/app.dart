import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/models/user_model.dart';
import 'core/network/api_client.dart';
import 'core/storage/session_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/responsive_shell.dart';
import 'core/widgets/state_views.dart';
import 'core/widgets/tailor_widgets.dart';
import 'features/admin/admin_console_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';

enum AppDestination { home, customers, orders, machines, profile }

/// Returns the permitted navigation destinations for the given user.
/// - Tailors & Organisation Owners (including dual-role users): all 5 tabs.
/// - Customers: Home, Orders, Profile only.
List<AppDestination> allowedDestinationsFor(UserModel user) {
  if (user.isTailorOrOwner) {
    return const [
      AppDestination.home,
      AppDestination.customers,
      AppDestination.orders,
      AppDestination.machines,
      AppDestination.profile,
    ];
  }
  return const [
    AppDestination.home,
    AppDestination.orders,
    AppDestination.profile,
  ];
}

bool canAccessDestination(UserModel user, AppDestination destination) {
  return allowedDestinationsFor(user).contains(destination);
}

/// Authenticated shell with role-based navigation and route guarding.
class AuthenticatedShell extends StatefulWidget {
  const AuthenticatedShell({
    super.key,
    required this.api,
    required this.user,
    required this.language,
    required this.onLanguageChanged,
    required this.onUserUpdated,
    required this.onSignOut,
    this.initialDestination = AppDestination.home,
  });

  final ApiClient api;
  final UserModel user;
  final String language;
  final ValueChanged<String> onLanguageChanged;
  final ValueChanged<UserModel> onUserUpdated;
  final VoidCallback onSignOut;
  final AppDestination initialDestination;

  @override
  State<AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<AuthenticatedShell> {
  late AppDestination _currentDestination;

  @override
  void initState() {
    super.initState();
    _currentDestination =
        canAccessDestination(widget.user, widget.initialDestination)
            ? widget.initialDestination
            : AppDestination.home;
  }

  @override
  void didUpdateWidget(covariant AuthenticatedShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!canAccessDestination(widget.user, _currentDestination)) {
      _currentDestination = AppDestination.home;
    }
  }

  NavDestinationItem _buildNavItem(AppDestination dest, bool isTa) {
    return switch (dest) {
      AppDestination.home => NavDestinationItem(
          label: isTa ? 'முகப்பு' : 'Home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
        ),
      AppDestination.customers => NavDestinationItem(
          label: isTa ? 'வாடிக்கையாளர்' : 'Customers',
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
        ),
      AppDestination.orders => NavDestinationItem(
          label: isTa ? 'ஆர்டர்' : 'Orders',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
      AppDestination.machines => NavDestinationItem(
          label: isTa ? 'இயந்திரம்' : 'Machines',
          iconWidget: const SewingMachineIcon(
            size: 24,
            color: AppColors.textSecondary,
          ),
          selectedIconWidget: const SewingMachineIcon(
            size: 24,
            color: AppColors.maroon,
            filled: true,
          ),
        ),
      AppDestination.profile => NavDestinationItem(
          label: isTa ? 'சுயவிவரம்' : 'Profile',
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
        ),
    };
  }

  Widget _buildBody(
    BuildContext context,
    AppDestination guardedDestination,
    bool isTa,
  ) {
    return switch (guardedDestination) {
      AppDestination.home => HomeScreen(
          user: widget.user,
          language: widget.language,
        ),
      AppDestination.customers => EmptyStateView(
          icon: Icons.people_outline,
          title: isTa ? 'வாடிக்கையாளர்கள்' : 'Customers',
          subtitle: isTa
              ? 'விரைவில் வருகிறது — வாடிக்கையாளர் விவரங்கள் மற்றும் அளவுகள் இங்கே நிர்வகிக்கப்படும்.'
              : 'Coming soon — customer records and measurements will be managed here.',
        ),
      AppDestination.orders => EmptyStateView(
          icon: Icons.receipt_long_outlined,
          title: isTa ? 'ஆர்டர்கள்' : 'Orders',
          subtitle: widget.user.isTailorOrOwner
              ? (isTa
                  ? 'விரைவில் வருகிறது — ஆர்டர் நிலை மற்றும் கட்டணங்கள் இங்கே நிர்வகிக்கப்படும்.'
                  : 'Coming soon — order tracking, photos and payments will appear here.')
              : (isTa
                  ? 'விரைவில் வருகிறது — உங்கள் தையல் ஆர்டர்கள் இங்கே காட்டப்படும்.'
                  : 'Coming soon — your stitching orders will appear here.'),
        ),
      AppDestination.machines => EmptyStateView(
          iconWidget: const SewingMachineIcon(
            size: 44,
            color: AppColors.maroon,
            filled: true,
          ),
          title: isTa ? 'இயந்திரங்கள் மற்றும் சேவை' : 'Machines & Service',
          subtitle: isTa
              ? 'விரைவில் வருகிறது — உங்கள் தையல் இயந்திரங்கள் மற்றும் சேவை கோரிக்கைகள் இங்கே காட்டப்படும்.'
              : 'Coming soon — your sewing machines and service requests will appear here.',
        ),
      AppDestination.profile => ProfileScreen(
          api: widget.api,
          user: widget.user,
          language: widget.language,
          onLanguageChanged: widget.onLanguageChanged,
          onUserUpdated: widget.onUserUpdated,
          onSignOut: widget.onSignOut,
          onOpenAdminConsole: () {
            if (!widget.user.isAdmin) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AdminConsoleScreen(
                  api: widget.api,
                  language: widget.language,
                ),
              ),
            );
          },
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isTa = widget.language == 'ta';
    final allowed = allowedDestinationsFor(widget.user);
    final guarded = canAccessDestination(widget.user, _currentDestination)
        ? _currentDestination
        : AppDestination.home;

    final navItems = allowed.map((d) => _buildNavItem(d, isTa)).toList();
    final selectedIndex = allowed.indexOf(guarded);

    return ResponsiveShell(
      selectedIndex: selectedIndex,
      onSelect: (index) {
        if (index < 0 || index >= allowed.length) return;
        final target = allowed[index];
        if (!canAccessDestination(widget.user, target)) return;
        setState(() => _currentDestination = target);
      },
      destinations: navItems,
      title: navItems[selectedIndex].label,
      isTamil: isTa,
      body: _buildBody(context, guarded, isTa),
    );
  }
}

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
    });
  }

  @override
  Widget build(BuildContext context) {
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

          return AuthenticatedShell(
            api: _api,
            user: _user!,
            language: _language,
            onLanguageChanged: _setLanguage,
            onUserUpdated: (u) => setState(() => _user = u),
            onSignOut: _signOut,
          );
        },
      ),
    );
  }
}
