// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'ThaiyalSync';

  @override
  String get tagline => 'Measure once, stitch always.';

  @override
  String get navHome => 'Home';

  @override
  String get navCustomers => 'Customers';

  @override
  String get navOrders => 'Orders';

  @override
  String get navMachines => 'Machines';

  @override
  String get navProfile => 'Profile';

  @override
  String get phoneLabel => 'Phone number';

  @override
  String get phoneHint => 'Enter 10-digit mobile number';

  @override
  String get sendOtp => 'Send OTP';

  @override
  String get verifyOtp => 'Verify OTP';

  @override
  String get otpLabel => '6-digit OTP code';

  @override
  String get otpSentTo => 'Enter the code sent to your phone';

  @override
  String get chooseRolesTitle => 'How will you use ThaiyalSync?';

  @override
  String get chooseRolesSubtitle => 'You can select more than one role.';

  @override
  String get roleCustomer => 'Customer';

  @override
  String get roleCustomerDesc => 'View your measurements, orders and requests.';

  @override
  String get roleHomeTailor => 'Home Tailor';

  @override
  String get roleHomeTailorDesc =>
      'Manage your customers, orders and machines.';

  @override
  String get roleOrgOwner => 'Organisation Owner';

  @override
  String get roleOrgOwnerDesc => 'Add tailors, assign work and track progress.';

  @override
  String get roleServiceProvider => 'Service Provider (request)';

  @override
  String get roleServiceProviderDesc =>
      'Needs admin approval before becoming active.';

  @override
  String get pendingApproval => 'Pending approval';

  @override
  String get activeLabel => 'Active';

  @override
  String get rejectedLabel => 'Rejected';

  @override
  String get continueBtn => 'Continue';

  @override
  String get saveBtn => 'Save';

  @override
  String get cancelBtn => 'Cancel';

  @override
  String get signOut => 'Sign out';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get tamil => 'Tamil';

  @override
  String get unitPreference => 'Measurement unit';

  @override
  String get inches => 'Inches (in)';

  @override
  String get centimetres => 'Centimetres (cm)';

  @override
  String get displayName => 'Display name';

  @override
  String get requestDeletion => 'Request data deletion';

  @override
  String get deletionReasonLabel => 'Reason (optional)';

  @override
  String get includesUnlinkedLabel =>
      'Also remove any unlinked records saved by tailors under my phone';

  @override
  String get unlinkedVerifyNote =>
      'An admin will verify ownership before unlinked records are removed.';

  @override
  String get submitRequest => 'Submit request';

  @override
  String get adminConsole => 'Admin Console';

  @override
  String get roleRequests => 'Role requests';

  @override
  String get deletionRequests => 'Deletion requests';

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String get complete => 'Complete';

  @override
  String get resolutionNotes => 'Resolution notes';

  @override
  String get verifyOwnershipCheck =>
      'I verified ownership of the unlinked records';

  @override
  String get comingInPhase2 => 'Available in Phase 2';

  @override
  String get comingInPhase3 => 'Available in Phase 3';

  @override
  String get comingInPhase6 => 'Available in Phase 6';

  @override
  String get homeReadyTitle => 'Welcome to ThaiyalSync';

  @override
  String get homeReadySubtitle =>
      'Order summaries will appear here once Orders are enabled in Phase 3.';

  @override
  String get retry => 'Retry';

  @override
  String get loading => 'Loading...';

  @override
  String get emptyState => 'Nothing here yet.';
}
