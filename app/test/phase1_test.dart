import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaiyalsync_app/core/config/app_config.dart';
import 'package:thaiyalsync_app/core/network/api_client.dart';
import 'package:thaiyalsync_app/core/theme/app_theme.dart';
import 'package:thaiyalsync_app/core/widgets/responsive_shell.dart';
import 'package:thaiyalsync_app/features/auth/role_selection_screen.dart';

void main() {
  test('AppTheme uses light mode and deep maroon accent', () {
    final theme = AppTheme.light();
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, AppColors.maroon);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
  });

  test('AppConfig uses 10.0.2.2 on Android emulator and localhost otherwise',
      () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:3000/api/v1');

    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(AppConfig.apiBaseUrl, 'http://localhost:3000/api/v1');

    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('RoleSelectionScreen allows signup roles and hides ORG_TAILOR/ADMIN',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: RoleSelectionScreen(
          api: ApiClient(),
          language: 'en',
          onRolesSaved: (_) {},
        ),
      ),
    );

    expect(find.text('Customer'), findsOneWidget);
    expect(find.text('Home Tailor'), findsOneWidget);
    expect(find.text('Organisation Owner'), findsOneWidget);
    expect(find.text('Service Provider'), findsOneWidget);
    expect(find.text('Needs approval'), findsOneWidget);
    expect(find.text('Organisation Tailor'), findsNothing);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('ResponsiveShell renders bottom nav on mobile width',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ResponsiveShell(
          selectedIndex: 0,
          onSelect: (_) {},
          destinations: const [
            NavDestinationItem(
              label: 'Home',
              icon: Icons.home_outlined,
              selectedIcon: Icons.home,
            ),
            NavDestinationItem(
              label: 'Profile',
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
            ),
          ],
          body: const Text('Body'),
        ),
      ),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('ResponsiveShell renders web sidebar with Material ancestor',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ResponsiveShell(
          selectedIndex: 0,
          onSelect: (_) {},
          destinations: const [
            NavDestinationItem(
              label: 'Home',
              icon: Icons.home_outlined,
              selectedIcon: Icons.home,
            ),
            NavDestinationItem(
              label: 'Profile',
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
            ),
          ],
          body: const Text('Body'),
        ),
      ),
    );

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
    // Verify each ListTile sits inside a Material painted with AppColors.surface.
    final listTileMaterial = find.ancestor(
      of: find.byType(ListTile).first,
      matching: find.byWidgetPredicate(
        (w) => w is Material && w.color == AppColors.surface,
      ),
    );
    expect(listTileMaterial, findsOneWidget);
  });
}
