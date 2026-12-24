import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_ta.dart';
import 'app_localizations_te.dart';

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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('ta'),
    Locale('te'),
  ];

  /// No description provided for @tagline.
  ///
  /// In ta, this message translates to:
  /// **'சரியான முடிவு, சிறந்த அறுவடை'**
  String get tagline;

  /// No description provided for @getStarted.
  ///
  /// In ta, this message translates to:
  /// **'தொடங்குங்கள்'**
  String get getStarted;

  /// No description provided for @continueBtn.
  ///
  /// In ta, this message translates to:
  /// **'தொடரவும்'**
  String get continueBtn;

  /// No description provided for @cancel.
  ///
  /// In ta, this message translates to:
  /// **'ரத்து செய்'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In ta, this message translates to:
  /// **'சேமி'**
  String get save;

  /// No description provided for @retry.
  ///
  /// In ta, this message translates to:
  /// **'மீண்டும் முயலவும்'**
  String get retry;

  /// No description provided for @optional.
  ///
  /// In ta, this message translates to:
  /// **'{label} (விருப்பம்)'**
  String optional(String label);

  /// No description provided for @yes.
  ///
  /// In ta, this message translates to:
  /// **'ஆம்'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In ta, this message translates to:
  /// **'இல்லை'**
  String get no;

  /// No description provided for @navToday.
  ///
  /// In ta, this message translates to:
  /// **'இன்று'**
  String get navToday;

  /// No description provided for @navPonds.
  ///
  /// In ta, this message translates to:
  /// **'குளம்'**
  String get navPonds;

  /// No description provided for @navPhoto.
  ///
  /// In ta, this message translates to:
  /// **'படம்'**
  String get navPhoto;

  /// No description provided for @navAsk.
  ///
  /// In ta, this message translates to:
  /// **'Aqua AI'**
  String get navAsk;

  /// No description provided for @navCrop.
  ///
  /// In ta, this message translates to:
  /// **'பயிர்'**
  String get navCrop;

  /// No description provided for @navOverview.
  ///
  /// In ta, this message translates to:
  /// **'சுருக்கம்'**
  String get navOverview;

  /// No description provided for @navFarms.
  ///
  /// In ta, this message translates to:
  /// **'பண்ணை'**
  String get navFarms;

  /// No description provided for @navTriage.
  ///
  /// In ta, this message translates to:
  /// **'அவசரம்'**
  String get navTriage;

  /// No description provided for @navVisits.
  ///
  /// In ta, this message translates to:
  /// **'வருகை'**
  String get navVisits;

  /// No description provided for @navAssistant.
  ///
  /// In ta, this message translates to:
  /// **'Aqua AI'**
  String get navAssistant;

  /// No description provided for @welcomeTitle.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் நிலையை முன்கூட்டியே அறியுங்கள்'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In ta, this message translates to:
  /// **'இறால், மீன் குளங்களுக்கான அளவீடுகள், எச்சரிக்கைகள், ஆலோசனைகள். இணையம் இல்லாமலும் இயங்கும்.'**
  String get welcomeBody;

  /// No description provided for @languageTitle.
  ///
  /// In ta, this message translates to:
  /// **'மொழியைத் தேர்ந்தெடுங்கள்'**
  String get languageTitle;

  /// No description provided for @languageNote.
  ///
  /// In ta, this message translates to:
  /// **'இதை அமைப்புகளில் பிறகு மாற்றலாம்.'**
  String get languageNote;

  /// No description provided for @introTitle.
  ///
  /// In ta, this message translates to:
  /// **'இந்தச் செயலி என்ன செய்கிறது'**
  String get introTitle;

  /// No description provided for @intro1.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் சென்சார்கள் அளவீடுகளை அனுப்பும். நீங்கள் தண்ணீரைப் படம் எடுத்தால் போதும்; அது இந்தப் போனில் இருந்து, இணையம் கிடைத்ததும் அனுப்பப்படும்.'**
  String get intro1;

  /// No description provided for @intro2.
  ///
  /// In ta, this message translates to:
  /// **'எந்தக் குளத்தை முதலில் கவனிக்க வேண்டும் என்று காணுங்கள். சமீபத்திய அளவீடு இல்லையென்றால் செயலி அதைச் சொல்லும்.'**
  String get intro2;

  /// No description provided for @intro3.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் மொழியில் பேசிக் கேளுங்கள். பதில்கள் உங்கள் குளத்தின் பதிவுகளைக் கொண்டே தரப்படும்.'**
  String get intro3;

  /// No description provided for @listen.
  ///
  /// In ta, this message translates to:
  /// **'கேளுங்கள்'**
  String get listen;

  /// No description provided for @stopListening.
  ///
  /// In ta, this message translates to:
  /// **'நிறுத்து'**
  String get stopListening;

  /// No description provided for @roleTitle.
  ///
  /// In ta, this message translates to:
  /// **'நீங்கள் யார்?'**
  String get roleTitle;

  /// No description provided for @roleFarmer.
  ///
  /// In ta, this message translates to:
  /// **'விவசாயி'**
  String get roleFarmer;

  /// No description provided for @roleFarmerHint.
  ///
  /// In ta, this message translates to:
  /// **'என் குளங்களை நானே கவனிக்கிறேன்'**
  String get roleFarmerHint;

  /// No description provided for @roleOfficer.
  ///
  /// In ta, this message translates to:
  /// **'மீன்வள விரிவாக்க அலுவலர்'**
  String get roleOfficer;

  /// No description provided for @roleOfficerHint.
  ///
  /// In ta, this message translates to:
  /// **'விவசாயிகளைச் சந்தித்து ஆலோசனை தருகிறேன்'**
  String get roleOfficerHint;

  /// No description provided for @officerNote.
  ///
  /// In ta, this message translates to:
  /// **'அலுவலர் கணக்குகளை உங்கள் துறை உருவாக்கும். அவர்கள் பதிவு செய்த எண்ணில் உள்நுழையுங்கள்.'**
  String get officerNote;

  /// No description provided for @phoneTitle.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் மொபைல் எண்ணில் உள்நுழையுங்கள்'**
  String get phoneTitle;

  /// No description provided for @phoneLabel.
  ///
  /// In ta, this message translates to:
  /// **'மொபைல் எண்'**
  String get phoneLabel;

  /// No description provided for @phoneNote.
  ///
  /// In ta, this message translates to:
  /// **'SMS மூலம் 6 இலக்கக் குறியீடு அனுப்புவோம்.'**
  String get phoneNote;

  /// No description provided for @phoneInvalid.
  ///
  /// In ta, this message translates to:
  /// **'6, 7, 8 அல்லது 9-ல் தொடங்கும் 10 இலக்க எண்ணை உள்ளிடுங்கள்.'**
  String get phoneInvalid;

  /// No description provided for @sendCode.
  ///
  /// In ta, this message translates to:
  /// **'குறியீடு அனுப்பு'**
  String get sendCode;

  /// No description provided for @codeTitle.
  ///
  /// In ta, this message translates to:
  /// **'குறியீட்டை உள்ளிடுங்கள்'**
  String get codeTitle;

  /// No description provided for @codeSentTo.
  ///
  /// In ta, this message translates to:
  /// **'{phone} எண்ணுக்கு அனுப்பப்பட்டது'**
  String codeSentTo(String phone);

  /// No description provided for @codeWrong.
  ///
  /// In ta, this message translates to:
  /// **'குறியீடு தவறு அல்லது காலாவதியாகிவிட்டது.'**
  String get codeWrong;

  /// No description provided for @verify.
  ///
  /// In ta, this message translates to:
  /// **'உள்நுழை'**
  String get verify;

  /// No description provided for @resend.
  ///
  /// In ta, this message translates to:
  /// **'புதிய குறியீடு அனுப்பு'**
  String get resend;

  /// No description provided for @resendIn.
  ///
  /// In ta, this message translates to:
  /// **'{n} வினாடியில் புதிய குறியீடு'**
  String resendIn(int n);

  /// No description provided for @changeNumber.
  ///
  /// In ta, this message translates to:
  /// **'எண்ணை மாற்று'**
  String get changeNumber;

  /// No description provided for @demoCode.
  ///
  /// In ta, this message translates to:
  /// **'டெமோ சர்வர்; SMS அனுப்பப்படவில்லை. குறியீடு: {code}'**
  String demoCode(String code);

  /// No description provided for @sessionExpired.
  ///
  /// In ta, this message translates to:
  /// **'நீங்கள் வெளியேற்றப்பட்டீர்கள். மீண்டும் உள்நுழையுங்கள்; இந்தப் போனில் சேமித்த பதிவுகள் அப்படியே உள்ளன.'**
  String get sessionExpired;

  /// No description provided for @failOffline.
  ///
  /// In ta, this message translates to:
  /// **'இணைப்பு இல்லை. மொபைல் டேட்டா அல்லது Wi-Fi-ஐச் சரிபாருங்கள்.'**
  String get failOffline;

  /// No description provided for @failServer.
  ///
  /// In ta, this message translates to:
  /// **'சர்வர் சரியாகப் பதிலளிக்கவில்லை. சில நிமிடங்களில் மீண்டும் முயலுங்கள்.'**
  String get failServer;

  /// No description provided for @failBusy.
  ///
  /// In ta, this message translates to:
  /// **'பல முறை முயன்றுவிட்டீர்கள். சிறிது நேரம் கழித்து முயலுங்கள்.'**
  String get failBusy;

  /// No description provided for @failForbidden.
  ///
  /// In ta, this message translates to:
  /// **'இந்தக் கணக்கிற்கு அனுமதி இல்லை.'**
  String get failForbidden;

  /// No description provided for @failConflict.
  ///
  /// In ta, this message translates to:
  /// **'வேறொருவர் இதை முன்பே மாற்றிவிட்டார்.'**
  String get failConflict;

  /// No description provided for @failInvalid.
  ///
  /// In ta, this message translates to:
  /// **'சர்வர் இந்த விவரங்களை ஏற்கவில்லை.'**
  String get failInvalid;

  /// No description provided for @failNotFound.
  ///
  /// In ta, this message translates to:
  /// **'இது இப்போது இல்லை.'**
  String get failNotFound;

  /// No description provided for @profileTitle.
  ///
  /// In ta, this message translates to:
  /// **'உங்களைப் பற்றி'**
  String get profileTitle;

  /// No description provided for @profileWhy.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் பெயரும் ஊரும் அலுவலருக்குத் தெரியும். மாவட்ட எச்சரிக்கைகள் உங்கள் மாவட்டத்தைப் பொறுத்தவை.'**
  String get profileWhy;

  /// No description provided for @name.
  ///
  /// In ta, this message translates to:
  /// **'பெயர்'**
  String get name;

  /// No description provided for @village.
  ///
  /// In ta, this message translates to:
  /// **'ஊர்'**
  String get village;

  /// No description provided for @district.
  ///
  /// In ta, this message translates to:
  /// **'மாவட்டம்'**
  String get district;

  /// No description provided for @required.
  ///
  /// In ta, this message translates to:
  /// **'இதை நிரப்பவும்.'**
  String get required;

  /// No description provided for @restrictedTitle.
  ///
  /// In ta, this message translates to:
  /// **'இந்தக் கணக்கால் செயலியைப் பயன்படுத்த முடியாது'**
  String get restrictedTitle;

  /// No description provided for @restrictedBody.
  ///
  /// In ta, this message translates to:
  /// **'இந்தச் செயலி விவசாயிகளுக்கும் விரிவாக்க அலுவலர்களுக்கும் உரியது. உங்கள் கணக்கின் பொறுப்பைச் சரிபார்க்கத் துறையிடம் கேளுங்கள்.'**
  String get restrictedBody;

  /// No description provided for @statusGood.
  ///
  /// In ta, this message translates to:
  /// **'நன்று'**
  String get statusGood;

  /// No description provided for @statusWatch.
  ///
  /// In ta, this message translates to:
  /// **'கவனம்'**
  String get statusWatch;

  /// No description provided for @statusCritical.
  ///
  /// In ta, this message translates to:
  /// **'உடனே செயல்படு'**
  String get statusCritical;

  /// No description provided for @statusUnknown.
  ///
  /// In ta, this message translates to:
  /// **'தெரியவில்லை'**
  String get statusUnknown;

  /// No description provided for @statusGoodLine.
  ///
  /// In ta, this message translates to:
  /// **'சமீபத்திய அளவீடுகள் வரம்புக்குள் உள்ளன.'**
  String get statusGoodLine;

  /// No description provided for @statusWatchLine.
  ///
  /// In ta, this message translates to:
  /// **'ஒரு அளவீடு வரம்பை நெருங்குகிறது அல்லது தாண்டியுள்ளது. விரைவில் மீண்டும் பாருங்கள்.'**
  String get statusWatchLine;

  /// No description provided for @statusCriticalLine.
  ///
  /// In ta, this message translates to:
  /// **'ஒரு அளவீடு பாதுகாப்பு வரம்பைத் தாண்டிவிட்டது. உடனே குளத்திற்குச் செல்லுங்கள்.'**
  String get statusCriticalLine;

  /// No description provided for @statusUnknownLine.
  ///
  /// In ta, this message translates to:
  /// **'சமீபத்திய சென்சார் அளவீடு இல்லை; அதனால் நிலை தெரியவில்லை.'**
  String get statusUnknownLine;

  /// No description provided for @oxygen.
  ///
  /// In ta, this message translates to:
  /// **'ஆக்சிஜன்'**
  String get oxygen;

  /// No description provided for @ph.
  ///
  /// In ta, this message translates to:
  /// **'pH'**
  String get ph;

  /// No description provided for @temperature.
  ///
  /// In ta, this message translates to:
  /// **'நீர் வெப்பநிலை'**
  String get temperature;

  /// No description provided for @salinity.
  ///
  /// In ta, this message translates to:
  /// **'உப்புத்தன்மை'**
  String get salinity;

  /// No description provided for @ammonia.
  ///
  /// In ta, this message translates to:
  /// **'அம்மோனியா'**
  String get ammonia;

  /// No description provided for @turbidity.
  ///
  /// In ta, this message translates to:
  /// **'கலங்கல்'**
  String get turbidity;

  /// No description provided for @limitLabel.
  ///
  /// In ta, this message translates to:
  /// **'வரம்பு {value}'**
  String limitLabel(String value);

  /// No description provided for @oxygenBelowLimit.
  ///
  /// In ta, this message translates to:
  /// **'{species} வகைக்கான {limit} mg/L வரம்பை விடக் குறைவு. ஏரேட்டரை இயக்குங்கள்; தீவனம் போடாதீர்கள்.'**
  String oxygenBelowLimit(String limit, String species);

  /// No description provided for @justNow.
  ///
  /// In ta, this message translates to:
  /// **'இப்போது'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In ta, this message translates to:
  /// **'{n} நிமிடம் முன்'**
  String minutesAgo(int n);

  /// No description provided for @hoursAgo.
  ///
  /// In ta, this message translates to:
  /// **'{n} மணி நேரம் முன்'**
  String hoursAgo(int n);

  /// No description provided for @daysAgo.
  ///
  /// In ta, this message translates to:
  /// **'{n} நாள் முன்'**
  String daysAgo(int n);

  /// No description provided for @sourceManual.
  ///
  /// In ta, this message translates to:
  /// **'கையால் பதிவு'**
  String get sourceManual;

  /// No description provided for @sourceSensor.
  ///
  /// In ta, this message translates to:
  /// **'சென்சார்'**
  String get sourceSensor;

  /// No description provided for @sourceImport.
  ///
  /// In ta, this message translates to:
  /// **'இறக்குமதி'**
  String get sourceImport;

  /// No description provided for @sourceSimulated.
  ///
  /// In ta, this message translates to:
  /// **'மாதிரி தரவு'**
  String get sourceSimulated;

  /// No description provided for @simulatedBanner.
  ///
  /// In ta, this message translates to:
  /// **'மாதிரி தரவு; உண்மையான குளத்தின் அளவீடு அல்ல'**
  String get simulatedBanner;

  /// No description provided for @offlineSince.
  ///
  /// In ta, this message translates to:
  /// **'இணைப்பு இல்லை. கடைசியாகப் புதுப்பித்தது {time}.'**
  String offlineSince(String time);

  /// No description provided for @offlineNever.
  ///
  /// In ta, this message translates to:
  /// **'இணைப்பு இல்லை. இன்னும் எதுவும் பதிவிறக்கப்படவில்லை.'**
  String get offlineNever;

  /// No description provided for @updatedAt.
  ///
  /// In ta, this message translates to:
  /// **'புதுப்பித்தது {time}'**
  String updatedAt(String time);

  /// No description provided for @updating.
  ///
  /// In ta, this message translates to:
  /// **'புதுப்பிக்கிறது…'**
  String get updating;

  /// No description provided for @updateFailed.
  ///
  /// In ta, this message translates to:
  /// **'புதுப்பிக்க முடியவில்லை. மீண்டும் முயலும்.'**
  String get updateFailed;

  /// No description provided for @waitingCount.
  ///
  /// In ta, this message translates to:
  /// **'{n} அனுப்பக் காத்திருக்கிறது'**
  String waitingCount(int n);

  /// No description provided for @refusedCount.
  ///
  /// In ta, this message translates to:
  /// **'{n} ஏற்கப்படவில்லை'**
  String refusedCount(int n);

  /// No description provided for @waiting.
  ///
  /// In ta, this message translates to:
  /// **'அனுப்பக் காத்திருக்கிறது'**
  String get waiting;

  /// No description provided for @refused.
  ///
  /// In ta, this message translates to:
  /// **'ஏற்கப்படவில்லை'**
  String get refused;

  /// No description provided for @greeting.
  ///
  /// In ta, this message translates to:
  /// **'வணக்கம், {name}'**
  String greeting(String name);

  /// No description provided for @otherPonds.
  ///
  /// In ta, this message translates to:
  /// **'மற்ற குளங்கள்'**
  String get otherPonds;

  /// No description provided for @tasksTitle.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் அலுவலரிடமிருந்து'**
  String get tasksTitle;

  /// No description provided for @markDone.
  ///
  /// In ta, this message translates to:
  /// **'முடிந்தது எனக் குறி'**
  String get markDone;

  /// No description provided for @cannotDo.
  ///
  /// In ta, this message translates to:
  /// **'இதைச் செய்ய இயலாது'**
  String get cannotDo;

  /// No description provided for @adviceTitle.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் மாவட்டத்திற்கான ஆலோசனை'**
  String get adviceTitle;

  /// No description provided for @noPonds.
  ///
  /// In ta, this message translates to:
  /// **'இன்னும் குளம் இல்லை'**
  String get noPonds;

  /// No description provided for @noPondsBody.
  ///
  /// In ta, this message translates to:
  /// **'சென்சார் அளவீடுகளைக் காண உங்கள் குளத்தைச் சேர்க்கவும்.'**
  String get noPondsBody;

  /// No description provided for @noPondsOfficer.
  ///
  /// In ta, this message translates to:
  /// **'உங்களுக்குக் குளங்கள் ஒதுக்கப்படவில்லை. மாவட்டத்தை அமைக்கத் துறையிடம் கேளுங்கள்.'**
  String get noPondsOfficer;

  /// No description provided for @addPond.
  ///
  /// In ta, this message translates to:
  /// **'குளம் சேர்'**
  String get addPond;

  /// No description provided for @pondName.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் பெயர்'**
  String get pondName;

  /// No description provided for @species.
  ///
  /// In ta, this message translates to:
  /// **'இனம்'**
  String get species;

  /// No description provided for @speciesVannamei.
  ///
  /// In ta, this message translates to:
  /// **'வனாமி இறால்'**
  String get speciesVannamei;

  /// No description provided for @speciesTilapia.
  ///
  /// In ta, this message translates to:
  /// **'கிஃப்ட் திலேப்பியா'**
  String get speciesTilapia;

  /// No description provided for @speciesMagur.
  ///
  /// In ta, this message translates to:
  /// **'நாட்டுக் கெளுத்தி (மாகூர்)'**
  String get speciesMagur;

  /// No description provided for @areaHectares.
  ///
  /// In ta, this message translates to:
  /// **'பரப்பு (ஹெக்டேர்)'**
  String get areaHectares;

  /// No description provided for @depthMeters.
  ///
  /// In ta, this message translates to:
  /// **'ஆழம் (மீட்டர்)'**
  String get depthMeters;

  /// No description provided for @checkPond.
  ///
  /// In ta, this message translates to:
  /// **'தண்ணீரைப் படம் எடு'**
  String get checkPond;

  /// No description provided for @readings.
  ///
  /// In ta, this message translates to:
  /// **'சமீபத்திய அளவீடுகள்'**
  String get readings;

  /// No description provided for @notMeasured.
  ///
  /// In ta, this message translates to:
  /// **'அளவிடவில்லை'**
  String get notMeasured;

  /// No description provided for @oxygenChart.
  ///
  /// In ta, this message translates to:
  /// **'கடந்த 3 நாட்களில் ஆக்சிஜன்'**
  String get oxygenChart;

  /// No description provided for @chartEmpty.
  ///
  /// In ta, this message translates to:
  /// **'கடந்த 3 நாட்களில் ஆக்சிஜன் அளவீடு இல்லை.'**
  String get chartEmpty;

  /// No description provided for @forecastTitle.
  ///
  /// In ta, this message translates to:
  /// **'அடுத்த 24 மணி நேரத்தில் எதிர்பார்க்கும் குறைந்த ஆக்சிஜன்'**
  String get forecastTitle;

  /// No description provided for @forecastRange.
  ///
  /// In ta, this message translates to:
  /// **'{low} முதல் {high} mg/L வரை, சுமார் {time}'**
  String forecastRange(String low, String high, String time);

  /// No description provided for @forecastNote.
  ///
  /// In ta, this message translates to:
  /// **'இந்தக் குளத்தின் முந்தைய அளவீடுகளைக் கொண்ட மதிப்பீடு. நேரடி அளவீட்டுக்கு மாற்றல்ல.'**
  String get forecastNote;

  /// No description provided for @forecastBelow.
  ///
  /// In ta, this message translates to:
  /// **'இந்தக் குளத்தில் வழக்கத்தை விட ஆக்சிஜன் ஏற்கனவே குறைவாக உள்ளது. எனவே அது எவ்வளவு குறையும் என்று முந்தைய அளவீடுகளால் கூற முடியாது. தொடர்ந்து அளவிடுங்கள்.'**
  String get forecastBelow;

  /// No description provided for @forecastNone.
  ///
  /// In ta, this message translates to:
  /// **'கணிப்பு இல்லை. கூடுதல் ஆக்சிஜன் அளவீடுகள் அல்லது இணைப்பு தேவை.'**
  String get forecastNone;

  /// No description provided for @riskTitle.
  ///
  /// In ta, this message translates to:
  /// **'நோய் அழுத்த அபாயம்'**
  String get riskTitle;

  /// No description provided for @riskLow.
  ///
  /// In ta, this message translates to:
  /// **'குறைவு'**
  String get riskLow;

  /// No description provided for @riskMedium.
  ///
  /// In ta, this message translates to:
  /// **'நடுத்தரம்'**
  String get riskMedium;

  /// No description provided for @riskHigh.
  ///
  /// In ta, this message translates to:
  /// **'அதிகம்'**
  String get riskHigh;

  /// No description provided for @riskNone.
  ///
  /// In ta, this message translates to:
  /// **'சமீபத்திய அளவீடுகள் இல்லாமல் மதிப்பிட முடியாது.'**
  String get riskNone;

  /// No description provided for @riskNote.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் அளவீடுகளைக் கொண்டு சர்வரில் உள்ள ஆபத்து மாதிரி கணித்தது.'**
  String get riskNote;

  /// No description provided for @feed7d.
  ///
  /// In ta, this message translates to:
  /// **'தீவனம், கடந்த 7 நாள்'**
  String get feed7d;

  /// No description provided for @deaths7d.
  ///
  /// In ta, this message translates to:
  /// **'இறப்பு, கடந்த 7 நாள்'**
  String get deaths7d;

  /// No description provided for @notRecorded.
  ///
  /// In ta, this message translates to:
  /// **'பதிவு இல்லை'**
  String get notRecorded;

  /// No description provided for @history.
  ///
  /// In ta, this message translates to:
  /// **'பதிவுகள்'**
  String get history;

  /// No description provided for @historyEmpty.
  ///
  /// In ta, this message translates to:
  /// **'இன்னும் பதிவு இல்லை.'**
  String get historyEmpty;

  /// No description provided for @callFarmer.
  ///
  /// In ta, this message translates to:
  /// **'விவசாயியை அழை'**
  String get callFarmer;

  /// No description provided for @callFailed.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போனில் அழைக்க முடியவில்லை.'**
  String get callFailed;

  /// No description provided for @photoTitle.
  ///
  /// In ta, this message translates to:
  /// **'தண்ணீர் படம்'**
  String get photoTitle;

  /// No description provided for @choosePond.
  ///
  /// In ta, this message translates to:
  /// **'எந்தக் குளம்?'**
  String get choosePond;

  /// No description provided for @pond.
  ///
  /// In ta, this message translates to:
  /// **'குளம்'**
  String get pond;

  /// No description provided for @sectionFeed.
  ///
  /// In ta, this message translates to:
  /// **'தீவனம்'**
  String get sectionFeed;

  /// No description provided for @sectionDeaths.
  ///
  /// In ta, this message translates to:
  /// **'இறப்பு'**
  String get sectionDeaths;

  /// No description provided for @tray.
  ///
  /// In ta, this message translates to:
  /// **'தீவனத் தட்டு'**
  String get tray;

  /// No description provided for @trayEmpty.
  ///
  /// In ta, this message translates to:
  /// **'காலி'**
  String get trayEmpty;

  /// No description provided for @trayPartial.
  ///
  /// In ta, this message translates to:
  /// **'சிறிது மீதம்'**
  String get trayPartial;

  /// No description provided for @trayFull.
  ///
  /// In ta, this message translates to:
  /// **'உண்ணவில்லை'**
  String get trayFull;

  /// No description provided for @notes.
  ///
  /// In ta, this message translates to:
  /// **'குறிப்பு'**
  String get notes;

  /// No description provided for @takePhoto.
  ///
  /// In ta, this message translates to:
  /// **'படம் எடு'**
  String get takePhoto;

  /// No description provided for @takeAgain.
  ///
  /// In ta, this message translates to:
  /// **'மீண்டும் எடு'**
  String get takeAgain;

  /// No description provided for @sendPhoto.
  ///
  /// In ta, this message translates to:
  /// **'படத்தை அனுப்பு'**
  String get sendPhoto;

  /// No description provided for @photoNote.
  ///
  /// In ta, this message translates to:
  /// **'படம் அந்த நேரத்தின் சென்சார் அளவீடுகளுடன் சேர்த்து வைக்கப்படும்; நீங்களும் உங்கள் அலுவலரும் பார்க்கலாம். படத்தை வைத்துச் செயலி தண்ணீரை மதிப்பிடாது.'**
  String get photoNote;

  /// No description provided for @photosTitle.
  ///
  /// In ta, this message translates to:
  /// **'தண்ணீர் படங்கள்'**
  String get photosTitle;

  /// No description provided for @photosEmpty.
  ///
  /// In ta, this message translates to:
  /// **'இன்னும் படங்கள் இல்லை.'**
  String get photosEmpty;

  /// No description provided for @photosFailed.
  ///
  /// In ta, this message translates to:
  /// **'அனுப்பிய படங்களைக் காட்ட முடியவில்லை. இணையம் தேவை.'**
  String get photosFailed;

  /// No description provided for @photoNoReadings.
  ///
  /// In ta, this message translates to:
  /// **'அந்த நேரத்தில் சென்சார் அளவீடு இல்லை.'**
  String get photoNoReadings;

  /// No description provided for @photoFailed.
  ///
  /// In ta, this message translates to:
  /// **'படத்தைத் திறக்க முடியவில்லை.'**
  String get photoFailed;

  /// No description provided for @savedOnPhone.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போனில் சேமிக்கப்பட்டது. இணைப்பு கிடைத்ததும் அனுப்பப்படும்.'**
  String get savedOnPhone;

  /// No description provided for @outOfRange.
  ///
  /// In ta, this message translates to:
  /// **'{min} முதல் {max} வரை இருக்க வேண்டும்.'**
  String outOfRange(String min, String max);

  /// No description provided for @numberInvalid.
  ///
  /// In ta, this message translates to:
  /// **'ஒரு எண்ணை உள்ளிடுங்கள்.'**
  String get numberInvalid;

  /// No description provided for @askTitle.
  ///
  /// In ta, this message translates to:
  /// **'Aqua AI'**
  String get askTitle;

  /// No description provided for @askHint.
  ///
  /// In ta, this message translates to:
  /// **'கேள்வியைத் தட்டச்சு செய்யுங்கள்'**
  String get askHint;

  /// No description provided for @askSend.
  ///
  /// In ta, this message translates to:
  /// **'கேள்'**
  String get askSend;

  /// No description provided for @askTapToSpeak.
  ///
  /// In ta, this message translates to:
  /// **'தொட்டுப் பேசுங்கள்'**
  String get askTapToSpeak;

  /// No description provided for @listening.
  ///
  /// In ta, this message translates to:
  /// **'கேட்கிறது…'**
  String get listening;

  /// No description provided for @thinking.
  ///
  /// In ta, this message translates to:
  /// **'பதிவுகளைப் பார்க்கிறது…'**
  String get thinking;

  /// No description provided for @askOxygen.
  ///
  /// In ta, this message translates to:
  /// **'இன்றிரவு ஆக்சிஜன் போதுமா?'**
  String get askOxygen;

  /// No description provided for @askFeed.
  ///
  /// In ta, this message translates to:
  /// **'இன்று எவ்வளவு தீவனம் போடலாம்?'**
  String get askFeed;

  /// No description provided for @askDeaths.
  ///
  /// In ta, this message translates to:
  /// **'இறப்பு ஏற்படுகிறது. என்ன செய்வது?'**
  String get askDeaths;

  /// No description provided for @askAmmonia.
  ///
  /// In ta, this message translates to:
  /// **'அம்மோனியா அதிகமா?'**
  String get askAmmonia;

  /// No description provided for @allPonds.
  ///
  /// In ta, this message translates to:
  /// **'பொதுக் கேள்வி'**
  String get allPonds;

  /// No description provided for @fromRecords.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் பதிவுகளிலிருந்து'**
  String get fromRecords;

  /// No description provided for @fromPhone.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போனிலேயே, சேமித்த பதிவுகளும் உள்ளமைந்த வழிகாட்டியும் கொண்டு தரப்பட்டது'**
  String get fromPhone;

  /// No description provided for @fromNano.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போனில் உள்ள Gemini Nano எழுதியது'**
  String get fromNano;

  /// No description provided for @fromAqua.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் பதிவுகளைக் கொண்டு Aqua AI எழுதியது. தவறாக இருக்கலாம்.'**
  String get fromAqua;

  /// No description provided for @missingData.
  ///
  /// In ta, this message translates to:
  /// **'அளவிடவில்லை: {list}'**
  String missingData(String list);

  /// No description provided for @contactOfficer.
  ///
  /// In ta, this message translates to:
  /// **'இதைப் பற்றி உங்கள் விரிவாக்க அலுவலரிடம் பேசுங்கள்.'**
  String get contactOfficer;

  /// No description provided for @sttUnavailable.
  ///
  /// In ta, this message translates to:
  /// **'இந்த மொழியில் குரல் உள்ளீடு இந்தப் போனில் இல்லை. கேள்வியைத் தட்டச்சு செய்யுங்கள்.'**
  String get sttUnavailable;

  /// No description provided for @micRefused.
  ///
  /// In ta, this message translates to:
  /// **'மைக்ரோஃபோனைப் பயன்படுத்த AquaVerse-க்கு அனுமதி இல்லை. போன் அமைப்புகளில் அனுமதியுங்கள், அல்லது தட்டச்சு செய்யுங்கள்.'**
  String get micRefused;

  /// No description provided for @ttsUnavailable.
  ///
  /// In ta, this message translates to:
  /// **'இந்த மொழிக்கான குரல் இந்தப் போனில் இல்லை. போனின் text-to-speech அமைப்பில் நிறுவுங்கள்.'**
  String get ttsUnavailable;

  /// No description provided for @cropDay.
  ///
  /// In ta, this message translates to:
  /// **'நாள் {n}'**
  String cropDay(int n);

  /// No description provided for @stockedOn.
  ///
  /// In ta, this message translates to:
  /// **'இருப்பு செய்த நாள் {date}'**
  String stockedOn(String date);

  /// No description provided for @stockCount.
  ///
  /// In ta, this message translates to:
  /// **'இருப்பு எண்ணிக்கை'**
  String get stockCount;

  /// No description provided for @stockingDate.
  ///
  /// In ta, this message translates to:
  /// **'இருப்பு செய்த தேதி'**
  String get stockingDate;

  /// No description provided for @noCrop.
  ///
  /// In ta, this message translates to:
  /// **'இந்தக் குளத்தில் பயிர் இல்லை'**
  String get noCrop;

  /// No description provided for @startCrop.
  ///
  /// In ta, this message translates to:
  /// **'பயிரைத் தொடங்கு'**
  String get startCrop;

  /// No description provided for @feedRecorded.
  ///
  /// In ta, this message translates to:
  /// **'பதிவான தீவனம்'**
  String get feedRecorded;

  /// No description provided for @deathsRecorded.
  ///
  /// In ta, this message translates to:
  /// **'பதிவான இறப்பு'**
  String get deathsRecorded;

  /// No description provided for @last90days.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போனில் உள்ள பதிவுகள் மட்டும்: அதிகபட்சம் கடந்த 90 நாள்.'**
  String get last90days;

  /// No description provided for @growthMissing.
  ///
  /// In ta, this message translates to:
  /// **'எடை, உயிர்வாழ்வு, அறுவடை மதிப்பீட்டுக்கு மாதிரி எடை தேவை; அது பதிவாகவில்லை.'**
  String get growthMissing;

  /// No description provided for @alertsTitle.
  ///
  /// In ta, this message translates to:
  /// **'எச்சரிக்கைகள்'**
  String get alertsTitle;

  /// No description provided for @noAlerts.
  ///
  /// In ta, this message translates to:
  /// **'திறந்த எச்சரிக்கை இல்லை'**
  String get noAlerts;

  /// No description provided for @noAlertsBody.
  ///
  /// In ta, this message translates to:
  /// **'எச்சரிக்கைகள் அளவீடுகளிலிருந்து வருகின்றன. அளவிடாத குளத்திற்கு எச்சரிக்கை வராது.'**
  String get noAlertsBody;

  /// No description provided for @acknowledge.
  ///
  /// In ta, this message translates to:
  /// **'பார்த்துவிட்டேன்'**
  String get acknowledge;

  /// No description provided for @seen.
  ///
  /// In ta, this message translates to:
  /// **'பார்த்தது'**
  String get seen;

  /// No description provided for @heldBack.
  ///
  /// In ta, this message translates to:
  /// **'நிறுத்தி வைக்கப்பட்டது: {reason}'**
  String heldBack(String reason);

  /// No description provided for @alertOxygen.
  ///
  /// In ta, this message translates to:
  /// **'குறைந்த ஆக்சிஜன்'**
  String get alertOxygen;

  /// No description provided for @alertAmmonia.
  ///
  /// In ta, this message translates to:
  /// **'அதிக அம்மோனியா'**
  String get alertAmmonia;

  /// No description provided for @alertPh.
  ///
  /// In ta, this message translates to:
  /// **'pH வரம்புக்கு வெளியே'**
  String get alertPh;

  /// No description provided for @alertMeasured.
  ///
  /// In ta, this message translates to:
  /// **'அளவு {value}, வரம்பு {limit}'**
  String alertMeasured(String value, String limit);

  /// No description provided for @notificationsTitle.
  ///
  /// In ta, this message translates to:
  /// **'அறிவிப்புகள்'**
  String get notificationsTitle;

  /// No description provided for @noNotifications.
  ///
  /// In ta, this message translates to:
  /// **'இன்னும் அறிவிப்பு இல்லை'**
  String get noNotifications;

  /// No description provided for @unsentTitle.
  ///
  /// In ta, this message translates to:
  /// **'இன்னும் அனுப்பாதவை'**
  String get unsentTitle;

  /// No description provided for @unsentEmpty.
  ///
  /// In ta, this message translates to:
  /// **'அனைத்தும் அனுப்பப்பட்டது'**
  String get unsentEmpty;

  /// No description provided for @sendAgain.
  ///
  /// In ta, this message translates to:
  /// **'மீண்டும் அனுப்பு'**
  String get sendAgain;

  /// No description provided for @discard.
  ///
  /// In ta, this message translates to:
  /// **'நீக்கு'**
  String get discard;

  /// No description provided for @discardTitle.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் பதிவை நீக்கவா?'**
  String get discardTitle;

  /// No description provided for @discardBody.
  ///
  /// In ta, this message translates to:
  /// **'இது இந்தப் போனில் மட்டுமே உள்ளது. மீட்க முடியாது.'**
  String get discardBody;

  /// No description provided for @kindLog.
  ///
  /// In ta, this message translates to:
  /// **'நீர் அளவீடு'**
  String get kindLog;

  /// No description provided for @kindFeeding.
  ///
  /// In ta, this message translates to:
  /// **'தீவனப் பதிவு'**
  String get kindFeeding;

  /// No description provided for @kindMortality.
  ///
  /// In ta, this message translates to:
  /// **'இறப்புப் பதிவு'**
  String get kindMortality;

  /// No description provided for @kindPond.
  ///
  /// In ta, this message translates to:
  /// **'புதிய குளம்'**
  String get kindPond;

  /// No description provided for @kindCrop.
  ///
  /// In ta, this message translates to:
  /// **'புதிய பயிர்'**
  String get kindCrop;

  /// No description provided for @kindVisit.
  ///
  /// In ta, this message translates to:
  /// **'கள வருகை'**
  String get kindVisit;

  /// No description provided for @kindTask.
  ///
  /// In ta, this message translates to:
  /// **'பணி'**
  String get kindTask;

  /// No description provided for @kindPhoto.
  ///
  /// In ta, this message translates to:
  /// **'படம்'**
  String get kindPhoto;

  /// No description provided for @settingsTitle.
  ///
  /// In ta, this message translates to:
  /// **'அமைப்புகள்'**
  String get settingsTitle;

  /// No description provided for @language.
  ///
  /// In ta, this message translates to:
  /// **'மொழி'**
  String get language;

  /// No description provided for @appearance.
  ///
  /// In ta, this message translates to:
  /// **'தோற்றம்'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In ta, this message translates to:
  /// **'போனைப் போல'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ta, this message translates to:
  /// **'ஒளி'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ta, this message translates to:
  /// **'இருள்'**
  String get themeDark;

  /// No description provided for @pushOn.
  ///
  /// In ta, this message translates to:
  /// **'செயலி மூடியிருந்தாலும் எச்சரிக்கைகள் வரும்.'**
  String get pushOn;

  /// No description provided for @pushChecked.
  ///
  /// In ta, this message translates to:
  /// **'செயலி மூடியிருக்கும்போது சுமார் 15 நிமிடத்திற்கு ஒருமுறை பார்க்கும். உடனடி எச்சரிக்கை இந்தப் பதிப்பில் அமைக்கப்படவில்லை.'**
  String get pushChecked;

  /// No description provided for @pushDenied.
  ///
  /// In ta, this message translates to:
  /// **'அணைக்கப்பட்டுள்ளது. இந்தப் போனில் எச்சரிக்கைகள் காட்டப்படாது.'**
  String get pushDenied;

  /// No description provided for @allowNotifications.
  ///
  /// In ta, this message translates to:
  /// **'அறிவிப்புகளை அனுமதி'**
  String get allowNotifications;

  /// No description provided for @onDeviceAi.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போனில் AI'**
  String get onDeviceAi;

  /// No description provided for @aiDownloadable.
  ///
  /// In ta, this message translates to:
  /// **'ஆஃப்லைன் பதில்களுக்கு Gemini Nano-வைப் பதிவிறக்கலாம். Wi-Fi பயன்படுத்துங்கள்.'**
  String get aiDownloadable;

  /// No description provided for @aiDownloading.
  ///
  /// In ta, this message translates to:
  /// **'Gemini Nano பதிவிறங்குகிறது.'**
  String get aiDownloading;

  /// No description provided for @aiUnavailable.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் போன் Gemini Nano-வை ஆதரிக்காது. ஆஃப்லைன் பதில்கள் உள்ளமைந்த வழிகாட்டியிலிருந்து வரும்.'**
  String get aiUnavailable;

  /// No description provided for @download.
  ///
  /// In ta, this message translates to:
  /// **'பதிவிறக்கு'**
  String get download;

  /// No description provided for @signOut.
  ///
  /// In ta, this message translates to:
  /// **'வெளியேறு'**
  String get signOut;

  /// No description provided for @signOutTitle.
  ///
  /// In ta, this message translates to:
  /// **'வெளியேறவா?'**
  String get signOutTitle;

  /// No description provided for @signOutBody.
  ///
  /// In ta, this message translates to:
  /// **'பண்ணைத் தரவு இந்தப் போனிலிருந்து நீக்கப்படும். மீண்டும் உள்நுழையப் புதிய குறியீடு தேவை.'**
  String get signOutBody;

  /// No description provided for @signOutUnsent.
  ///
  /// In ta, this message translates to:
  /// **'{n} பதிவுகள் இன்னும் அனுப்பப்படவில்லை. மீண்டும் உள்நுழையும் வரை இந்தப் போனில் இருக்கும்.'**
  String signOutUnsent(int n);

  /// No description provided for @helpTitle.
  ///
  /// In ta, this message translates to:
  /// **'குள வழிகாட்டி'**
  String get helpTitle;

  /// No description provided for @helpNote.
  ///
  /// In ta, this message translates to:
  /// **'இணையம் இல்லாமலும் இயங்கும். இது பொது வழிகாட்டுதல்; உங்கள் குளத்தை அலுவலர் அறிவார்.'**
  String get helpNote;

  /// No description provided for @guideOxygenTitle.
  ///
  /// In ta, this message translates to:
  /// **'ஆக்சிஜன் குறைவு'**
  String get guideOxygenTitle;

  /// No description provided for @guideOxygen.
  ///
  /// In ta, this message translates to:
  /// **'எல்லா ஏரேட்டர்களையும் உடனே இயக்குங்கள். ஆக்சிஜன் சீராகும் வரை தீவனத்தை நிறுத்துங்கள். சூரிய உதயத்திற்கு முன் ஆக்சிஜன் மிகக் குறைவாக இருக்கும்; அப்போது அளவீட்டைப் பாருங்கள். மேற்பரப்பில் மூச்சுத் திணறுவதும் கரையோரம் கூடுவதும் அவசர நிலை.'**
  String get guideOxygen;

  /// No description provided for @guideAmmoniaTitle.
  ///
  /// In ta, this message translates to:
  /// **'அம்மோனியா அதிகம்'**
  String get guideAmmoniaTitle;

  /// No description provided for @guideAmmonia.
  ///
  /// In ta, this message translates to:
  /// **'தீவனத்தைக் குறைக்கவும்; உண்ணாத தீவனம் அம்மோனியாவாக மாறும். ஏரேட்டரைத் தொடர்ந்து இயக்குங்கள். pH, வெப்பநிலை உயரும்போது அம்மோனியா அதிகத் தீங்கு செய்யும். அதிக நீர் மாற்றத்திற்கு முன் அலுவலரிடம் கேளுங்கள்.'**
  String get guideAmmonia;

  /// No description provided for @guideFeedTitle.
  ///
  /// In ta, this message translates to:
  /// **'எவ்வளவு தீவனம்'**
  String get guideFeedTitle;

  /// No description provided for @guideFeed.
  ///
  /// In ta, this message translates to:
  /// **'தீவனத் தட்டைப் பார்த்து முடிவு செய்யுங்கள். தட்டு காலியாக இருந்தால் சிறிது கூட்டலாம்; மீதமிருந்தால் குறைக்கவும். ஆக்சிஜன் குறைவாக இருக்கும்போதும் கனமழையிலும் தீவனம் போடாதீர்கள். சரியான அளவுக்கு மாதிரி எடை தேவை.'**
  String get guideFeed;

  /// No description provided for @guideDeathsTitle.
  ///
  /// In ta, this message translates to:
  /// **'இறப்பு ஏற்படுகிறது'**
  String get guideDeathsTitle;

  /// No description provided for @guideDeaths.
  ///
  /// In ta, this message translates to:
  /// **'முதலில் ஆக்சிஜன் அளவீட்டைப் பாருங்கள். இறந்தவற்றை எண்ணி அகற்றுங்கள். நீர், வலை, உயிரினங்களை வேறு குளத்திற்கு மாற்றாதீர்கள். ஆய்வகச் சோதனைக்குச் சிலவற்றைப் பனிக்கட்டியில் வைத்து, அன்றே அலுவலரை அழையுங்கள்.'**
  String get guideDeaths;

  /// No description provided for @guideWaterTitle.
  ///
  /// In ta, this message translates to:
  /// **'pH, உப்புத்தன்மை, மழை'**
  String get guideWaterTitle;

  /// No description provided for @guideWater.
  ///
  /// In ta, this message translates to:
  /// **'pH-ஐ அதிகாலையிலும் பிற்பகலிலும் பாருங்கள்; பெரிய மாற்றம் உயிரினங்களுக்கு அழுத்தம் தரும். கனமழை உப்புத்தன்மை, pH, வெப்பநிலையை விரைவாகக் குறைக்கும்; மழைக்குப் பின் அளவீடுகளைப் பார்த்து ஏரேட்டரை இயக்கத்தில் வையுங்கள்.'**
  String get guideWater;

  /// No description provided for @guideHarvestTitle.
  ///
  /// In ta, this message translates to:
  /// **'எப்போது அறுவடை'**
  String get guideHarvestTitle;

  /// No description provided for @guideHarvest.
  ///
  /// In ta, this message translates to:
  /// **'மாதிரி எடை, அந்த அளவுக்கு வாங்குபவர் தரும் விலை, உயிரினங்களின் நலம் ஆகியவற்றைக் கொண்டு முடிவு செய்யுங்கள். இந்தச் செயலியில் சந்தை விலை இல்லை. மாதிரி எடுக்க அலுவலரின் உதவியைக் கேளுங்கள்.'**
  String get guideHarvest;

  /// No description provided for @guideTreatmentTitle.
  ///
  /// In ta, this message translates to:
  /// **'மருந்துகளும் இரசாயனங்களும்'**
  String get guideTreatmentTitle;

  /// No description provided for @guideTreatment.
  ///
  /// In ta, this message translates to:
  /// **'மருந்து அல்லது அளவை இந்தச் செயலி பரிந்துரைக்காது. தவறான மருந்து பயிரை அழிக்கும் அல்லது விற்க முடியாமல் செய்யும். விரிவாக்க அலுவலரிடம் அல்லது மீன் நல ஆய்வகத்திடம் கேளுங்கள்.'**
  String get guideTreatment;

  /// No description provided for @localReading.
  ///
  /// In ta, this message translates to:
  /// **'{pond}: {name} {value}, {time}.'**
  String localReading(String pond, String name, String value, String time);

  /// No description provided for @localStale.
  ///
  /// In ta, this message translates to:
  /// **'இந்த அளவீடு பழையது; இப்போதைய நிலையைக் காட்டாது. சென்சார் இயங்குகிறதா என்று பாருங்கள்.'**
  String get localStale;

  /// No description provided for @overviewNeeds.
  ///
  /// In ta, this message translates to:
  /// **'முதலில் கவனிக்க வேண்டியவை'**
  String get overviewNeeds;

  /// No description provided for @overviewCalm.
  ///
  /// In ta, this message translates to:
  /// **'உள்ள அளவீடுகளின்படி எந்தக் குளமும் வரம்பை நெருங்கவில்லை.'**
  String get overviewCalm;

  /// No description provided for @countFarmers.
  ///
  /// In ta, this message translates to:
  /// **'விவசாயிகள்'**
  String get countFarmers;

  /// No description provided for @countPonds.
  ///
  /// In ta, this message translates to:
  /// **'குளங்கள்'**
  String get countPonds;

  /// No description provided for @countVisitsToday.
  ///
  /// In ta, this message translates to:
  /// **'இன்றைய வருகைகள்'**
  String get countVisitsToday;

  /// No description provided for @countOverdue.
  ///
  /// In ta, this message translates to:
  /// **'தாமதமான வருகைகள்'**
  String get countOverdue;

  /// No description provided for @countTasks.
  ///
  /// In ta, this message translates to:
  /// **'நிலுவைப் பணிகள்'**
  String get countTasks;

  /// No description provided for @searchFarms.
  ///
  /// In ta, this message translates to:
  /// **'விவசாயி, குளம் அல்லது ஊரைத் தேடு'**
  String get searchFarms;

  /// No description provided for @noMatches.
  ///
  /// In ta, this message translates to:
  /// **'பொருந்துவது எதுவும் இல்லை.'**
  String get noMatches;

  /// No description provided for @triageNote.
  ///
  /// In ta, this message translates to:
  /// **'மிக அவசரமானவை முதலில். சமீபத்திய அளவீடு இல்லாதவை, நன்றாக உள்ளவற்றுக்கு முன் வரும்.'**
  String get triageNote;

  /// No description provided for @planVisit.
  ///
  /// In ta, this message translates to:
  /// **'வருகை திட்டமிடு'**
  String get planVisit;

  /// No description provided for @visitWhen.
  ///
  /// In ta, this message translates to:
  /// **'தேதியும் நேரமும்'**
  String get visitWhen;

  /// No description provided for @visitPurpose.
  ///
  /// In ta, this message translates to:
  /// **'நோக்கம்'**
  String get visitPurpose;

  /// No description provided for @visitPlanned.
  ///
  /// In ta, this message translates to:
  /// **'திட்டமிட்டது'**
  String get visitPlanned;

  /// No description provided for @visitOverdue.
  ///
  /// In ta, this message translates to:
  /// **'தாமதம்'**
  String get visitOverdue;

  /// No description provided for @visitCompleted.
  ///
  /// In ta, this message translates to:
  /// **'முடிந்தது'**
  String get visitCompleted;

  /// No description provided for @visitCancelled.
  ///
  /// In ta, this message translates to:
  /// **'ரத்து'**
  String get visitCancelled;

  /// No description provided for @completeVisit.
  ///
  /// In ta, this message translates to:
  /// **'வருகையை முடி'**
  String get completeVisit;

  /// No description provided for @cancelVisit.
  ///
  /// In ta, this message translates to:
  /// **'வருகையை ரத்து செய்'**
  String get cancelVisit;

  /// No description provided for @observations.
  ///
  /// In ta, this message translates to:
  /// **'நீங்கள் கண்டது'**
  String get observations;

  /// No description provided for @recommendations.
  ///
  /// In ta, this message translates to:
  /// **'நீங்கள் கூறிய ஆலோசனை'**
  String get recommendations;

  /// No description provided for @followUp.
  ///
  /// In ta, this message translates to:
  /// **'அடுத்த வருகைத் தேதி'**
  String get followUp;

  /// No description provided for @noVisits.
  ///
  /// In ta, this message translates to:
  /// **'திட்டமிட்ட வருகை இல்லை'**
  String get noVisits;

  /// No description provided for @noVisitsBody.
  ///
  /// In ta, this message translates to:
  /// **'குளத்தின் பக்கத்திலிருந்து திட்டமிடுங்கள்.'**
  String get noVisitsBody;

  /// No description provided for @giveTask.
  ///
  /// In ta, this message translates to:
  /// **'பணி கொடு'**
  String get giveTask;

  /// No description provided for @taskKind.
  ///
  /// In ta, this message translates to:
  /// **'வகை'**
  String get taskKind;

  /// No description provided for @taskAeration.
  ///
  /// In ta, this message translates to:
  /// **'காற்றூட்டல்'**
  String get taskAeration;

  /// No description provided for @taskFeeding.
  ///
  /// In ta, this message translates to:
  /// **'தீவனம்'**
  String get taskFeeding;

  /// No description provided for @taskWater.
  ///
  /// In ta, this message translates to:
  /// **'நீர் மாற்றம்'**
  String get taskWater;

  /// No description provided for @taskSampling.
  ///
  /// In ta, this message translates to:
  /// **'மாதிரி எடுத்தல்'**
  String get taskSampling;

  /// No description provided for @taskOther.
  ///
  /// In ta, this message translates to:
  /// **'மற்றவை'**
  String get taskOther;

  /// No description provided for @instructions.
  ///
  /// In ta, this message translates to:
  /// **'விவசாயி செய்ய வேண்டியது'**
  String get instructions;

  /// No description provided for @dueBy.
  ///
  /// In ta, this message translates to:
  /// **'{date}-க்குள்'**
  String dueBy(String date);

  /// No description provided for @taskOpen.
  ///
  /// In ta, this message translates to:
  /// **'நிலுவை'**
  String get taskOpen;

  /// No description provided for @taskDone.
  ///
  /// In ta, this message translates to:
  /// **'முடிந்தது'**
  String get taskDone;

  /// No description provided for @taskDeclined.
  ///
  /// In ta, this message translates to:
  /// **'செய்ய இயலவில்லை'**
  String get taskDeclined;

  /// No description provided for @tasksForPond.
  ///
  /// In ta, this message translates to:
  /// **'இந்தக் குளத்திற்கான பணிகள்'**
  String get tasksForPond;

  /// No description provided for @version.
  ///
  /// In ta, this message translates to:
  /// **'பதிப்பு {version}'**
  String version(String version);

  /// No description provided for @aiAvailable.
  ///
  /// In ta, this message translates to:
  /// **'Gemini Nano தயார். ஆங்கிலத்தில் ஆஃப்லைன் பதில்களை எழுதும்.'**
  String get aiAvailable;

  /// No description provided for @alertRight.
  ///
  /// In ta, this message translates to:
  /// **'இந்த எச்சரிக்கை சரியா?'**
  String get alertRight;

  /// No description provided for @thanks.
  ///
  /// In ta, this message translates to:
  /// **'குறித்துக்கொண்டோம். எச்சரிக்கைகளை மேம்படுத்த உதவும்.'**
  String get thanks;

  /// No description provided for @finishCrop.
  ///
  /// In ta, this message translates to:
  /// **'பயிர் அறுவடை முடிந்தது'**
  String get finishCrop;

  /// No description provided for @finishCropTitle.
  ///
  /// In ta, this message translates to:
  /// **'இந்தப் பயிரை முடிக்கவா?'**
  String get finishCropTitle;

  /// No description provided for @finishCropBody.
  ///
  /// In ta, this message translates to:
  /// **'இதன் பதிவுகள் பாதுகாக்கப்படும். பிறகு இந்தக் குளத்தில் புதிய பயிரைத் தொடங்கலாம்.'**
  String get finishCropBody;

  /// No description provided for @clear.
  ///
  /// In ta, this message translates to:
  /// **'அழி'**
  String get clear;

  /// No description provided for @openAlerts.
  ///
  /// In ta, this message translates to:
  /// **'திறந்த எச்சரிக்கைகள்: {n}'**
  String openAlerts(int n);

  /// No description provided for @legacyCount.
  ///
  /// In ta, this message translates to:
  /// **'முந்தைய பதிப்பிலிருந்து {n}, அனுப்பப்படவில்லை'**
  String legacyCount(int n);

  /// No description provided for @legacyLeft.
  ///
  /// In ta, this message translates to:
  /// **'இந்தச் செயலியின் முந்தைய பதிப்பிலிருந்து அனுப்பப்படாத பதிவுகள்: {n}. அவை இந்தக் கணக்கில் இல்லாத குளங்களுக்கானவை. அவை இன்னும் இந்தப் போனில் உள்ளன.'**
  String legacyLeft(int n);

  /// No description provided for @widgetName.
  ///
  /// In ta, this message translates to:
  /// **'என் குளம்'**
  String get widgetName;

  /// No description provided for @widgetDescription.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் குளத்தின் ஆக்சிஜனும் நிலையும்'**
  String get widgetDescription;

  /// No description provided for @widgetEmpty.
  ///
  /// In ta, this message translates to:
  /// **'உங்கள் குளத்தை இங்கே காண AquaVerse-ஐத் திறக்கவும்.'**
  String get widgetEmpty;

  /// No description provided for @widgetAdd.
  ///
  /// In ta, this message translates to:
  /// **'என் குளத்தை முகப்புத் திரையில் காட்டு'**
  String get widgetAdd;

  /// No description provided for @widgetAddBody.
  ///
  /// In ta, this message translates to:
  /// **'செயலியைத் திறக்காமலே ஆக்சிஜனும் நிலையும்'**
  String get widgetAddBody;

  /// No description provided for @batteryTitle.
  ///
  /// In ta, this message translates to:
  /// **'எச்சரிக்கைகள் தாமதமாக வரலாம்'**
  String get batteryTitle;

  /// No description provided for @batteryBody.
  ///
  /// In ta, this message translates to:
  /// **'பேட்டரி சேமிப்பு அவற்றைத் தாமதிக்கலாம். இங்கே தட்டி, பேட்டரி பகுதியில் பின்னணிச் செயல்பாட்டை அனுமதியுங்கள்.'**
  String get batteryBody;

  /// No description provided for @widgetOxygenLow.
  ///
  /// In ta, this message translates to:
  /// **'{limit} mg/L-ஐ விடக் குறைவு. ஏரேட்டரை இயக்குங்கள்; தீவனம் போடாதீர்கள்.'**
  String widgetOxygenLow(String limit);

  /// No description provided for @widgetTemperature.
  ///
  /// In ta, this message translates to:
  /// **'நீர்'**
  String get widgetTemperature;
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
      <String>['en', 'hi', 'ta', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'ta':
      return AppLocalizationsTa();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
