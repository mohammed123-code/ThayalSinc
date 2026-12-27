import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ta.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ta')
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'ThaiyalSync'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Measure once, stitch always.'**
  String get tagline;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get navCustomers;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @navMachines.
  ///
  /// In en, this message translates to:
  /// **'Machines'**
  String get navMachines;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneLabel;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'Enter 10-digit mobile number'**
  String get phoneHint;

  /// No description provided for @sendOtp.
  ///
  /// In en, this message translates to:
  /// **'Send OTP'**
  String get sendOtp;

  /// No description provided for @verifyOtp.
  ///
  /// In en, this message translates to:
  /// **'Verify OTP'**
  String get verifyOtp;

  /// No description provided for @otpLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit OTP code'**
  String get otpLabel;

  /// No description provided for @otpSentTo.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to your phone'**
  String get otpSentTo;

  /// No description provided for @chooseRolesTitle.
  ///
  /// In en, this message translates to:
  /// **'How will you use ThaiyalSync?'**
  String get chooseRolesTitle;

  /// No description provided for @chooseRolesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You can select more than one role.'**
  String get chooseRolesSubtitle;

  /// No description provided for @roleCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get roleCustomer;

  /// No description provided for @roleCustomerDesc.
  ///
  /// In en, this message translates to:
  /// **'View your measurements, orders and requests.'**
  String get roleCustomerDesc;

  /// No description provided for @roleHomeTailor.
  ///
  /// In en, this message translates to:
  /// **'Home Tailor'**
  String get roleHomeTailor;

  /// No description provided for @roleHomeTailorDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage your customers, orders and machines.'**
  String get roleHomeTailorDesc;

  /// No description provided for @roleOrgOwner.
  ///
  /// In en, this message translates to:
  /// **'Organisation Owner'**
  String get roleOrgOwner;

  /// No description provided for @roleOrgOwnerDesc.
  ///
  /// In en, this message translates to:
  /// **'Add tailors, assign work and track progress.'**
  String get roleOrgOwnerDesc;

  /// No description provided for @roleServiceProvider.
  ///
  /// In en, this message translates to:
  /// **'Service Provider (request)'**
  String get roleServiceProvider;

  /// No description provided for @roleServiceProviderDesc.
  ///
  /// In en, this message translates to:
  /// **'Needs admin approval before becoming active.'**
  String get roleServiceProviderDesc;

  /// No description provided for @pendingApproval.
  ///
  /// In en, this message translates to:
  /// **'Pending approval'**
  String get pendingApproval;

  /// No description provided for @activeLabel.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeLabel;

  /// No description provided for @rejectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get rejectedLabel;

  /// No description provided for @continueBtn.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBtn;

  /// No description provided for @saveBtn.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveBtn;

  /// No description provided for @cancelBtn.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelBtn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @tamil.
  ///
  /// In en, this message translates to:
  /// **'Tamil'**
  String get tamil;

  /// No description provided for @unitPreference.
  ///
  /// In en, this message translates to:
  /// **'Measurement unit'**
  String get unitPreference;

  /// No description provided for @inches.
  ///
  /// In en, this message translates to:
  /// **'Inches (in)'**
  String get inches;

  /// No description provided for @centimetres.
  ///
  /// In en, this message translates to:
  /// **'Centimetres (cm)'**
  String get centimetres;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @requestDeletion.
  ///
  /// In en, this message translates to:
  /// **'Request data deletion'**
  String get requestDeletion;

  /// No description provided for @deletionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get deletionReasonLabel;

  /// No description provided for @includesUnlinkedLabel.
  ///
  /// In en, this message translates to:
  /// **'Also remove any unlinked records saved by tailors under my phone'**
  String get includesUnlinkedLabel;

  /// No description provided for @unlinkedVerifyNote.
  ///
  /// In en, this message translates to:
  /// **'An admin will verify ownership before unlinked records are removed.'**
  String get unlinkedVerifyNote;

  /// No description provided for @submitRequest.
  ///
  /// In en, this message translates to:
  /// **'Submit request'**
  String get submitRequest;

  /// No description provided for @adminConsole.
  ///
  /// In en, this message translates to:
  /// **'Admin Console'**
  String get adminConsole;

  /// No description provided for @roleRequests.
  ///
  /// In en, this message translates to:
  /// **'Role requests'**
  String get roleRequests;

  /// No description provided for @deletionRequests.
  ///
  /// In en, this message translates to:
  /// **'Deletion requests'**
  String get deletionRequests;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @resolutionNotes.
  ///
  /// In en, this message translates to:
  /// **'Resolution notes'**
  String get resolutionNotes;

  /// No description provided for @verifyOwnershipCheck.
  ///
  /// In en, this message translates to:
  /// **'I verified ownership of the unlinked records'**
  String get verifyOwnershipCheck;

  /// No description provided for @comingInPhase2.
  ///
  /// In en, this message translates to:
  /// **'Available in Phase 2'**
  String get comingInPhase2;

  /// No description provided for @comingInPhase3.
  ///
  /// In en, this message translates to:
  /// **'Available in Phase 3'**
  String get comingInPhase3;

  /// No description provided for @comingInPhase6.
  ///
  /// In en, this message translates to:
  /// **'Available in Phase 6'**
  String get comingInPhase6;

  /// No description provided for @homeReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to ThaiyalSync'**
  String get homeReadyTitle;

  /// No description provided for @homeReadySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Order summaries will appear here once Orders are enabled in Phase 3.'**
  String get homeReadySubtitle;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @emptyState.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get emptyState;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ta'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ta':
      return AppLocalizationsTa();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
