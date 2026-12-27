import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thaiyalsync_app/app.dart';
import 'package:thaiyalsync_app/core/config/app_config.dart';
import 'package:thaiyalsync_app/core/models/user_model.dart';
import 'package:thaiyalsync_app/core/network/api_client.dart';
import 'package:thaiyalsync_app/core/theme/app_theme.dart';
import 'package:thaiyalsync_app/core/widgets/responsive_shell.dart';
import 'package:thaiyalsync_app/core/widgets/tailor_widgets.dart';
import 'package:thaiyalsync_app/features/auth/login_screen.dart';
import 'package:thaiyalsync_app/features/auth/otp_screen.dart';
import 'package:thaiyalsync_app/features/auth/role_selection_screen.dart';
import 'package:thaiyalsync_app/features/customers/customer_form_screen.dart';
import 'package:thaiyalsync_app/features/customers/customers_screen.dart';
import 'package:thaiyalsync_app/features/home/home_screen.dart';
import 'package:thaiyalsync_app/features/orders/order_detail_screen.dart';
import 'package:thaiyalsync_app/features/orders/order_draft_storage.dart';
import 'package:thaiyalsync_app/features/orders/order_form_screen.dart';
import 'package:thaiyalsync_app/features/orders/order_models.dart';
import 'package:thaiyalsync_app/features/orders/orders_screen.dart';
import 'package:thaiyalsync_app/features/profile/profile_screen.dart';

void main() {
  const customerOnly = UserModel(
    id: 'cust-1',
    phoneLast4: '1111',
    displayName: 'Ananya',
    preferredLanguage: 'en',
    unitPreference: 'in',
    roles: [
      UserRoleEntry(role: AppRole.customer, status: RoleStatus.active),
    ],
    activeRoles: [AppRole.customer],
  );

  const tailorUser = UserModel(
    id: 'tailor-1',
    phoneLast4: '3210',
    displayName: 'Meera',
    preferredLanguage: 'ta',
    unitPreference: 'in',
    roles: [
      UserRoleEntry(role: AppRole.homeTailor, status: RoleStatus.active),
      UserRoleEntry(role: AppRole.serviceProvider, status: RoleStatus.pending),
    ],
    activeRoles: [AppRole.homeTailor],
  );

  const orgOwnerUser = UserModel(
    id: 'owner-1',
    phoneLast4: '2222',
    displayName: 'Karthik',
    preferredLanguage: 'en',
    unitPreference: 'cm',
    roles: [
      UserRoleEntry(role: AppRole.orgOwner, status: RoleStatus.active),
    ],
    activeRoles: [AppRole.orgOwner],
  );

  const dualRoleUser = UserModel(
    id: 'dual-1',
    phoneLast4: '4444',
    displayName: 'Priya',
    preferredLanguage: 'en',
    unitPreference: 'in',
    roles: [
      UserRoleEntry(role: AppRole.customer, status: RoleStatus.active),
      UserRoleEntry(role: AppRole.homeTailor, status: RoleStatus.active),
    ],
    activeRoles: [AppRole.customer, AppRole.homeTailor],
  );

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

  test('allowedDestinationsFor & route guards enforce role-based access', () {
    expect(
      allowedDestinationsFor(customerOnly),
      [AppDestination.home, AppDestination.orders, AppDestination.profile],
    );
    expect(canAccessDestination(customerOnly, AppDestination.customers), isFalse);
    expect(canAccessDestination(customerOnly, AppDestination.machines), isFalse);

    const tailorMenu = [
      AppDestination.home,
      AppDestination.customers,
      AppDestination.orders,
      AppDestination.machines,
      AppDestination.profile,
    ];
    expect(allowedDestinationsFor(tailorUser), tailorMenu);
    expect(allowedDestinationsFor(orgOwnerUser), tailorMenu);
    expect(allowedDestinationsFor(dualRoleUser), tailorMenu);
  });

  testWidgets('Customer sees 3 nav items and is guarded from Customers route',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AuthenticatedShell(
          api: ApiClient(),
          user: customerOnly,
          language: 'en',
          onLanguageChanged: (_) {},
          onUserUpdated: (_) {},
          onSignOut: () {},
          initialDestination: AppDestination.customers,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Customers'), findsNothing);
    expect(find.text('Machines'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Dual-role user sees full 5-item tailor menu with SewingMachineIcon',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AuthenticatedShell(
          api: ApiClient(),
          user: dualRoleUser,
          language: 'en',
          onLanguageChanged: (_) {},
          onUserUpdated: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Machines'), findsOneWidget);
    expect(find.byType(SewingMachineIcon), findsWidgets);
  });

  testWidgets('Customer Home shows customer-focused text and Coming soon',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        home: Scaffold(
          body: HomeScreen(
            api: ApiClient(),
            user: customerOnly,
            language: 'en',
          ),
        ),
      ),
    );

    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.textContaining('late orders'), findsNothing);
    expect(find.textContaining('pending balance'), findsNothing);
    expect(find.textContaining('Phase 3'), findsNothing);
  });

  test('formatRupees formats whole paise cleanly without floating point', () {
    expect(formatRupees(80000), '₹800');
    expect(formatRupees(30000), '₹300');
    expect(formatRupees(50000), '₹500');
    expect(formatRupees(50050), '₹500.50');
  });

  testWidgets('Tailor Home shows Today at a Glance & New order button, and OrdersScreen renders',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: HomeScreen(
            api: ApiClient(),
            user: tailorUser,
            language: 'en',
          ),
        ),
      ),
    );
    expect(find.text('Today at a Glance'), findsOneWidget);
    expect(find.text('New order'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: OrdersScreen(
            api: ApiClient(),
            language: 'ta',
          ),
        ),
      ),
    );
    expect(find.text('புதிய ஆர்டர்'), findsOneWidget);
    expect(find.text('QR தேடு'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Phase 3B OrderDraftStorage saves, deduplicates, and removes offline drafts',
      () async {
    SharedPreferences.setMockInitialValues({});
    final storage = OrderDraftStorage();

    final draft = OfflineOrderDraft(
      clientDraftId: 'draft-1',
      customerId: 'cust-1',
      customerName: 'Test Kumar',
      garmentType: 'Shirt',
      quantity: 1,
      dueDateIso: '2026-12-28T12:00:00.000Z',
      pricePaise: 80000,
      advancePaise: 30000,
      advanceMethod: 'CASH',
      createdAtIso: '2026-12-27T10:00:00.000Z',
    );

    await storage.saveDraft(draft);
    await storage.saveDraft(draft); // retry save with same ID must not duplicate
    final list = await storage.listDrafts();
    expect(list, hasLength(1));
    expect(list.first.clientDraftId, 'draft-1');
    expect(list.first.toApiPayload()['clientDraftId'], 'draft-1');

    await storage.removeDraft('draft-1');
    expect(await storage.listDrafts(), isEmpty);
  });

  testWidgets('Phase 3B OrderFormScreen renders Create Order & Save Offline Draft',
      (tester) async {
    final mockClient = MockClient((req) async {
      return http.Response('[]', 200);
    });
    final api = ApiClient(client: mockClient);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: OrderFormScreen(
          api: api,
          language: 'en',
          initialCustomerId: 'cust-1',
          initialCustomerName: 'Test Kumar',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Order'), findsOneWidget);
    expect(find.text('Save Offline Draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Phase 3B OrderDetailScreen renders Photos, QR Tag, and Ready-for-Pickup SMS',
      (tester) async {
    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/orders/order-1')) {
        return http.Response(
          jsonEncode({
            'id': 'order-1',
            'orderNumber': 'TS-20261227-ABCD',
            'qrToken': 'qr-opaque-token-123',
            'customerId': 'cust-1',
            'customerName': 'Test Kumar',
            'phoneLast4': '6666',
            'garmentType': 'Shirt',
            'quantity': 1,
            'dueDate': '2026-12-28T12:00:00.000Z',
            'pricePaise': 80000,
            'paidPaise': 30000,
            'balancePaise': 50000,
            'status': 'READY',
            'isLate': false,
            'isDueToday': false,
            'statusHistory': [],
            'payments': [],
            'photos': [],
            'notifications': [
              {
                'id': 'notif-1',
                'channel': 'SMS_MOCK',
                'recipientLast4': '6666',
                'message': 'ThaiyalSync: Ready for pickup.',
                'status': 'MOCK_SENT',
                'createdAt': '2026-12-27T10:00:00.000Z',
              },
            ],
          }),
          200,
        );
      }
      return http.Response('{}', 200);
    });
    final api = ApiClient(client: mockClient);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: OrderDetailScreen(
          api: api,
          orderId: 'order-1',
          language: 'en',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cloth & Design Photos'), findsOneWidget);
    expect(find.text('Cloth'), findsOneWidget);
    expect(find.text('Design'), findsOneWidget);
    expect(find.text('Cloth Bundle QR Tag'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('qr-opaque-token-123'), findsOneWidget);
    expect(find.text('Ready-for-Pickup SMS'), findsOneWidget);
    expect(find.text('Pickup Notices'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tamil role badges and Tamil tagline render properly',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AuthenticatedShell(
          api: ApiClient(),
          user: tailorUser,
          language: 'ta',
          onLanguageChanged: (_) {},
          onUserUpdated: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text('ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'),
      findsOneWidget,
    );
    expect(find.text('வீட்டுத் தையல்காரர்'), findsOneWidget);
    expect(find.text('சேவை வழங்குநர் (ஒப்புதல் தேவை)'), findsOneWidget);
    expect(find.text('இன்றைய நிலை'), findsOneWidget);
    expect(find.text('புதிய ஆர்டர்'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tagline appears only once per screen on Login and Home',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(
          api: ApiClient(),
          language: 'en',
          onLanguageChanged: (_) {},
          onOtpSent: (_, __) {},
        ),
      ),
    );
    expect(find.text('Measure once, stitch always.'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AuthenticatedShell(
          api: ApiClient(),
          user: tailorUser,
          language: 'en',
          onLanguageChanged: (_) {},
          onUserUpdated: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    expect(find.text('Measure once, stitch always.'), findsOneWidget);
  });

  testWidgets('Phase 2A CustomerFormScreen & CustomersScreen render in English and Tamil',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CustomerFormScreen(
          api: ApiClient(),
          language: 'ta',
        ),
      ),
    );
    expect(find.text('புதிய வாடிக்கையாளர்'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CustomersScreen(
            api: ApiClient(),
            language: 'en',
            defaultUnit: 'in',
          ),
        ),
      ),
    );
    expect(find.text('Add Customer'), findsOneWidget);
    expect(find.text('Templates'), findsOneWidget);
    expect(find.text('Re-check due'), findsOneWidget);
    expect(tester.takeException(), isNull);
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

    // Tapping Customer then Home Tailor keeps only Home Tailor selected (single-select).
    await tester.tap(find.text('Customer'));
    await tester.pump();
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

    await tester.tap(find.text('Home Tailor'));
    await tester.pump();
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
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
    final listTileMaterial = find.ancestor(
      of: find.byType(ListTile).first,
      matching: find.byWidgetPredicate(
        (w) => w is Material && w.color == AppColors.surface,
      ),
    );
    expect(listTileMaterial, findsOneWidget);
  });

  testWidgets('Tamil screens & 5-tab nav render without overflow on small Android (360x640)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final screens = <Widget>[
      AuthenticatedShell(
        api: ApiClient(),
        user: tailorUser,
        language: 'ta',
        onLanguageChanged: (_) {},
        onUserUpdated: (_) {},
        onSignOut: () {},
      ),
      LoginScreen(
        api: ApiClient(),
        language: 'ta',
        onLanguageChanged: (_) {},
        onOtpSent: (_, __) {},
      ),
      OtpScreen(
        api: ApiClient(),
        language: 'ta',
        phone: '+919876543210',
        devCode: '123456',
        onVerified: (_, __) {},
        onBack: () {},
      ),
      RoleSelectionScreen(
        api: ApiClient(),
        language: 'ta',
        onRolesSaved: (_) {},
      ),
      Scaffold(
        body: ProfileScreen(
          api: ApiClient(),
          user: tailorUser,
          language: 'ta',
          onLanguageChanged: (_) {},
          onUserUpdated: (_) {},
          onSignOut: () {},
          onOpenAdminConsole: () {},
        ),
      ),
    ];

    for (final screen in screens) {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: screen));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}
