// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get tagline => 'சரியான முடிவு, சிறந்த அறுவடை';

  @override
  String get getStarted => 'தொடங்குங்கள்';

  @override
  String get continueBtn => 'தொடரவும்';

  @override
  String get cancel => 'ரத்து செய்';

  @override
  String get save => 'சேமி';

  @override
  String get retry => 'மீண்டும் முயலவும்';

  @override
  String optional(String label) {
    return '$label (விருப்பம்)';
  }

  @override
  String get yes => 'ஆம்';

  @override
  String get no => 'இல்லை';

  @override
  String get navToday => 'இன்று';

  @override
  String get navPonds => 'குளம்';

  @override
  String get navPhoto => 'படம்';

  @override
  String get navAsk => 'Aqua AI';

  @override
  String get navCrop => 'பயிர்';

  @override
  String get navOverview => 'சுருக்கம்';

  @override
  String get navFarms => 'பண்ணை';

  @override
  String get navTriage => 'அவசரம்';

  @override
  String get navVisits => 'வருகை';

  @override
  String get navAssistant => 'Aqua AI';

  @override
  String get welcomeTitle => 'குளத்தின் நிலையை முன்கூட்டியே அறியுங்கள்';

  @override
  String get welcomeBody =>
      'இறால், மீன் குளங்களுக்கான அளவீடுகள், எச்சரிக்கைகள், ஆலோசனைகள். இணையம் இல்லாமலும் இயங்கும்.';

  @override
  String get languageTitle => 'மொழியைத் தேர்ந்தெடுங்கள்';

  @override
  String get languageNote => 'இதை அமைப்புகளில் பிறகு மாற்றலாம்.';

  @override
  String get introTitle => 'இந்தச் செயலி என்ன செய்கிறது';

  @override
  String get intro1 =>
      'குளத்தின் சென்சார்கள் அளவீடுகளை அனுப்பும். நீங்கள் தண்ணீரைப் படம் எடுத்தால் போதும்; அது இந்தப் போனில் இருந்து, இணையம் கிடைத்ததும் அனுப்பப்படும்.';

  @override
  String get intro2 =>
      'எந்தக் குளத்தை முதலில் கவனிக்க வேண்டும் என்று காணுங்கள். சமீபத்திய அளவீடு இல்லையென்றால் செயலி அதைச் சொல்லும்.';

  @override
  String get intro3 =>
      'உங்கள் மொழியில் பேசிக் கேளுங்கள். பதில்கள் உங்கள் குளத்தின் பதிவுகளைக் கொண்டே தரப்படும்.';

  @override
  String get listen => 'கேளுங்கள்';

  @override
  String get stopListening => 'நிறுத்து';

  @override
  String get roleTitle => 'நீங்கள் யார்?';

  @override
  String get roleFarmer => 'விவசாயி';

  @override
  String get roleFarmerHint => 'என் குளங்களை நானே கவனிக்கிறேன்';

  @override
  String get roleOfficer => 'மீன்வள விரிவாக்க அலுவலர்';

  @override
  String get roleOfficerHint => 'விவசாயிகளைச் சந்தித்து ஆலோசனை தருகிறேன்';

  @override
  String get officerNote =>
      'அலுவலர் கணக்குகளை உங்கள் துறை உருவாக்கும். அவர்கள் பதிவு செய்த எண்ணில் உள்நுழையுங்கள்.';

  @override
  String get phoneTitle => 'உங்கள் மொபைல் எண்ணில் உள்நுழையுங்கள்';

  @override
  String get phoneLabel => 'மொபைல் எண்';

  @override
  String get phoneNote => 'SMS மூலம் 6 இலக்கக் குறியீடு அனுப்புவோம்.';

  @override
  String get phoneInvalid =>
      '6, 7, 8 அல்லது 9-ல் தொடங்கும் 10 இலக்க எண்ணை உள்ளிடுங்கள்.';

  @override
  String get sendCode => 'குறியீடு அனுப்பு';

  @override
  String get codeTitle => 'குறியீட்டை உள்ளிடுங்கள்';

  @override
  String codeSentTo(String phone) {
    return '$phone எண்ணுக்கு அனுப்பப்பட்டது';
  }

  @override
  String get codeWrong => 'குறியீடு தவறு அல்லது காலாவதியாகிவிட்டது.';

  @override
  String get verify => 'உள்நுழை';

  @override
  String get resend => 'புதிய குறியீடு அனுப்பு';

  @override
  String resendIn(int n) {
    return '$n வினாடியில் புதிய குறியீடு';
  }

  @override
  String get changeNumber => 'எண்ணை மாற்று';

  @override
  String demoCode(String code) {
    return 'டெமோ சர்வர்; SMS அனுப்பப்படவில்லை. குறியீடு: $code';
  }

  @override
  String get sessionExpired =>
      'நீங்கள் வெளியேற்றப்பட்டீர்கள். மீண்டும் உள்நுழையுங்கள்; இந்தப் போனில் சேமித்த பதிவுகள் அப்படியே உள்ளன.';

  @override
  String get failOffline =>
      'இணைப்பு இல்லை. மொபைல் டேட்டா அல்லது Wi-Fi-ஐச் சரிபாருங்கள்.';

  @override
  String get failServer =>
      'சர்வர் சரியாகப் பதிலளிக்கவில்லை. சில நிமிடங்களில் மீண்டும் முயலுங்கள்.';

  @override
  String get failBusy =>
      'பல முறை முயன்றுவிட்டீர்கள். சிறிது நேரம் கழித்து முயலுங்கள்.';

  @override
  String get failForbidden => 'இந்தக் கணக்கிற்கு அனுமதி இல்லை.';

  @override
  String get failConflict => 'வேறொருவர் இதை முன்பே மாற்றிவிட்டார்.';

  @override
  String get failInvalid => 'சர்வர் இந்த விவரங்களை ஏற்கவில்லை.';

  @override
  String get failNotFound => 'இது இப்போது இல்லை.';

  @override
  String get profileTitle => 'உங்களைப் பற்றி';

  @override
  String get profileWhy =>
      'உங்கள் பெயரும் ஊரும் அலுவலருக்குத் தெரியும். மாவட்ட எச்சரிக்கைகள் உங்கள் மாவட்டத்தைப் பொறுத்தவை.';

  @override
  String get name => 'பெயர்';

  @override
  String get village => 'ஊர்';

  @override
  String get district => 'மாவட்டம்';

  @override
  String get required => 'இதை நிரப்பவும்.';

  @override
  String get restrictedTitle => 'இந்தக் கணக்கால் செயலியைப் பயன்படுத்த முடியாது';

  @override
  String get restrictedBody =>
      'இந்தச் செயலி விவசாயிகளுக்கும் விரிவாக்க அலுவலர்களுக்கும் உரியது. உங்கள் கணக்கின் பொறுப்பைச் சரிபார்க்கத் துறையிடம் கேளுங்கள்.';

  @override
  String get statusGood => 'நன்று';

  @override
  String get statusWatch => 'கவனம்';

  @override
  String get statusCritical => 'உடனே செயல்படு';

  @override
  String get statusUnknown => 'தெரியவில்லை';

  @override
  String get statusGoodLine => 'சமீபத்திய அளவீடுகள் வரம்புக்குள் உள்ளன.';

  @override
  String get statusWatchLine =>
      'ஒரு அளவீடு வரம்பை நெருங்குகிறது அல்லது தாண்டியுள்ளது. விரைவில் மீண்டும் பாருங்கள்.';

  @override
  String get statusCriticalLine =>
      'ஒரு அளவீடு பாதுகாப்பு வரம்பைத் தாண்டிவிட்டது. உடனே குளத்திற்குச் செல்லுங்கள்.';

  @override
  String get statusUnknownLine =>
      'சமீபத்திய சென்சார் அளவீடு இல்லை; அதனால் நிலை தெரியவில்லை.';

  @override
  String get oxygen => 'ஆக்சிஜன்';

  @override
  String get ph => 'pH';

  @override
  String get temperature => 'நீர் வெப்பநிலை';

  @override
  String get salinity => 'உப்புத்தன்மை';

  @override
  String get ammonia => 'அம்மோனியா';

  @override
  String get turbidity => 'கலங்கல்';

  @override
  String limitLabel(String value) {
    return 'வரம்பு $value';
  }

  @override
  String oxygenBelowLimit(String limit, String species) {
    return '$species வகைக்கான $limit mg/L வரம்பை விடக் குறைவு. ஏரேட்டரை இயக்குங்கள்; தீவனம் போடாதீர்கள்.';
  }

  @override
  String get justNow => 'இப்போது';

  @override
  String minutesAgo(int n) {
    return '$n நிமிடம் முன்';
  }

  @override
  String hoursAgo(int n) {
    return '$n மணி நேரம் முன்';
  }

  @override
  String daysAgo(int n) {
    return '$n நாள் முன்';
  }

  @override
  String get sourceManual => 'கையால் பதிவு';

  @override
  String get sourceSensor => 'சென்சார்';

  @override
  String get sourceImport => 'இறக்குமதி';

  @override
  String get sourceSimulated => 'மாதிரி தரவு';

  @override
  String get simulatedBanner => 'மாதிரி தரவு; உண்மையான குளத்தின் அளவீடு அல்ல';

  @override
  String offlineSince(String time) {
    return 'இணைப்பு இல்லை. கடைசியாகப் புதுப்பித்தது $time.';
  }

  @override
  String get offlineNever =>
      'இணைப்பு இல்லை. இன்னும் எதுவும் பதிவிறக்கப்படவில்லை.';

  @override
  String updatedAt(String time) {
    return 'புதுப்பித்தது $time';
  }

  @override
  String get updating => 'புதுப்பிக்கிறது…';

  @override
  String get updateFailed => 'புதுப்பிக்க முடியவில்லை. மீண்டும் முயலும்.';

  @override
  String waitingCount(int n) {
    return '$n அனுப்பக் காத்திருக்கிறது';
  }

  @override
  String refusedCount(int n) {
    return '$n ஏற்கப்படவில்லை';
  }

  @override
  String get waiting => 'அனுப்பக் காத்திருக்கிறது';

  @override
  String get refused => 'ஏற்கப்படவில்லை';

  @override
  String greeting(String name) {
    return 'வணக்கம், $name';
  }

  @override
  String get otherPonds => 'மற்ற குளங்கள்';

  @override
  String get tasksTitle => 'உங்கள் அலுவலரிடமிருந்து';

  @override
  String get markDone => 'முடிந்தது எனக் குறி';

  @override
  String get cannotDo => 'இதைச் செய்ய இயலாது';

  @override
  String get adviceTitle => 'உங்கள் மாவட்டத்திற்கான ஆலோசனை';

  @override
  String get noPonds => 'இன்னும் குளம் இல்லை';

  @override
  String get noPondsBody =>
      'சென்சார் அளவீடுகளைக் காண உங்கள் குளத்தைச் சேர்க்கவும்.';

  @override
  String get noPondsOfficer =>
      'உங்களுக்குக் குளங்கள் ஒதுக்கப்படவில்லை. மாவட்டத்தை அமைக்கத் துறையிடம் கேளுங்கள்.';

  @override
  String get addPond => 'குளம் சேர்';

  @override
  String get pondName => 'குளத்தின் பெயர்';

  @override
  String get species => 'இனம்';

  @override
  String get speciesVannamei => 'வனாமி இறால்';

  @override
  String get speciesTilapia => 'கிஃப்ட் திலேப்பியா';

  @override
  String get speciesMagur => 'நாட்டுக் கெளுத்தி (மாகூர்)';

  @override
  String get areaHectares => 'பரப்பு (ஹெக்டேர்)';

  @override
  String get depthMeters => 'ஆழம் (மீட்டர்)';

  @override
  String get checkPond => 'தண்ணீரைப் படம் எடு';

  @override
  String get readings => 'சமீபத்திய அளவீடுகள்';

  @override
  String get notMeasured => 'அளவிடவில்லை';

  @override
  String get oxygenChart => 'கடந்த 3 நாட்களில் ஆக்சிஜன்';

  @override
  String get chartEmpty => 'கடந்த 3 நாட்களில் ஆக்சிஜன் அளவீடு இல்லை.';

  @override
  String get forecastTitle =>
      'அடுத்த 24 மணி நேரத்தில் எதிர்பார்க்கும் குறைந்த ஆக்சிஜன்';

  @override
  String forecastRange(String low, String high, String time) {
    return '$low முதல் $high mg/L வரை, சுமார் $time';
  }

  @override
  String get forecastNote =>
      'இந்தக் குளத்தின் முந்தைய அளவீடுகளைக் கொண்ட மதிப்பீடு. நேரடி அளவீட்டுக்கு மாற்றல்ல.';

  @override
  String get forecastBelow =>
      'இந்தக் குளத்தில் வழக்கத்தை விட ஆக்சிஜன் ஏற்கனவே குறைவாக உள்ளது. எனவே அது எவ்வளவு குறையும் என்று முந்தைய அளவீடுகளால் கூற முடியாது. தொடர்ந்து அளவிடுங்கள்.';

  @override
  String get forecastNone =>
      'கணிப்பு இல்லை. கூடுதல் ஆக்சிஜன் அளவீடுகள் அல்லது இணைப்பு தேவை.';

  @override
  String get riskTitle => 'நோய் அழுத்த அபாயம்';

  @override
  String get riskLow => 'குறைவு';

  @override
  String get riskMedium => 'நடுத்தரம்';

  @override
  String get riskHigh => 'அதிகம்';

  @override
  String get riskNone => 'சமீபத்திய அளவீடுகள் இல்லாமல் மதிப்பிட முடியாது.';

  @override
  String get riskNote =>
      'குளத்தின் அளவீடுகளைக் கொண்டு சர்வரில் உள்ள ஆபத்து மாதிரி கணித்தது.';

  @override
  String get feed7d => 'தீவனம், கடந்த 7 நாள்';

  @override
  String get deaths7d => 'இறப்பு, கடந்த 7 நாள்';

  @override
  String get notRecorded => 'பதிவு இல்லை';

  @override
  String get history => 'பதிவுகள்';

  @override
  String get historyEmpty => 'இன்னும் பதிவு இல்லை.';

  @override
  String get callFarmer => 'விவசாயியை அழை';

  @override
  String get callFailed => 'இந்தப் போனில் அழைக்க முடியவில்லை.';

  @override
  String get photoTitle => 'தண்ணீர் படம்';

  @override
  String get choosePond => 'எந்தக் குளம்?';

  @override
  String get pond => 'குளம்';

  @override
  String get sectionFeed => 'தீவனம்';

  @override
  String get sectionDeaths => 'இறப்பு';

  @override
  String get tray => 'தீவனத் தட்டு';

  @override
  String get trayEmpty => 'காலி';

  @override
  String get trayPartial => 'சிறிது மீதம்';

  @override
  String get trayFull => 'உண்ணவில்லை';

  @override
  String get notes => 'குறிப்பு';

  @override
  String get takePhoto => 'படம் எடு';

  @override
  String get takeAgain => 'மீண்டும் எடு';

  @override
  String get sendPhoto => 'படத்தை அனுப்பு';

  @override
  String get photoNote =>
      'படம் அந்த நேரத்தின் சென்சார் அளவீடுகளுடன் சேர்த்து வைக்கப்படும்; நீங்களும் உங்கள் அலுவலரும் பார்க்கலாம். படத்தை வைத்துச் செயலி தண்ணீரை மதிப்பிடாது.';

  @override
  String get photosTitle => 'தண்ணீர் படங்கள்';

  @override
  String get photosEmpty => 'இன்னும் படங்கள் இல்லை.';

  @override
  String get photosFailed =>
      'அனுப்பிய படங்களைக் காட்ட முடியவில்லை. இணையம் தேவை.';

  @override
  String get photoNoReadings => 'அந்த நேரத்தில் சென்சார் அளவீடு இல்லை.';

  @override
  String get photoFailed => 'படத்தைத் திறக்க முடியவில்லை.';

  @override
  String get savedOnPhone =>
      'இந்தப் போனில் சேமிக்கப்பட்டது. இணைப்பு கிடைத்ததும் அனுப்பப்படும்.';

  @override
  String outOfRange(String min, String max) {
    return '$min முதல் $max வரை இருக்க வேண்டும்.';
  }

  @override
  String get numberInvalid => 'ஒரு எண்ணை உள்ளிடுங்கள்.';

  @override
  String get askTitle => 'Aqua AI';

  @override
  String get askHint => 'கேள்வியைத் தட்டச்சு செய்யுங்கள்';

  @override
  String get askSend => 'கேள்';

  @override
  String get askTapToSpeak => 'தொட்டுப் பேசுங்கள்';

  @override
  String get listening => 'கேட்கிறது…';

  @override
  String get thinking => 'பதிவுகளைப் பார்க்கிறது…';

  @override
  String get askOxygen => 'இன்றிரவு ஆக்சிஜன் போதுமா?';

  @override
  String get askFeed => 'இன்று எவ்வளவு தீவனம் போடலாம்?';

  @override
  String get askDeaths => 'இறப்பு ஏற்படுகிறது. என்ன செய்வது?';

  @override
  String get askAmmonia => 'அம்மோனியா அதிகமா?';

  @override
  String get allPonds => 'பொதுக் கேள்வி';

  @override
  String get fromRecords => 'குளத்தின் பதிவுகளிலிருந்து';

  @override
  String get fromPhone =>
      'இந்தப் போனிலேயே, சேமித்த பதிவுகளும் உள்ளமைந்த வழிகாட்டியும் கொண்டு தரப்பட்டது';

  @override
  String get fromNano => 'இந்தப் போனில் உள்ள Gemini Nano எழுதியது';

  @override
  String get fromAqua =>
      'குளத்தின் பதிவுகளைக் கொண்டு Aqua AI எழுதியது. தவறாக இருக்கலாம்.';

  @override
  String missingData(String list) {
    return 'அளவிடவில்லை: $list';
  }

  @override
  String get contactOfficer =>
      'இதைப் பற்றி உங்கள் விரிவாக்க அலுவலரிடம் பேசுங்கள்.';

  @override
  String get sttUnavailable =>
      'இந்த மொழியில் குரல் உள்ளீடு இந்தப் போனில் இல்லை. கேள்வியைத் தட்டச்சு செய்யுங்கள்.';

  @override
  String get micRefused =>
      'மைக்ரோஃபோனைப் பயன்படுத்த AquaVerse-க்கு அனுமதி இல்லை. போன் அமைப்புகளில் அனுமதியுங்கள், அல்லது தட்டச்சு செய்யுங்கள்.';

  @override
  String get ttsUnavailable =>
      'இந்த மொழிக்கான குரல் இந்தப் போனில் இல்லை. போனின் text-to-speech அமைப்பில் நிறுவுங்கள்.';

  @override
  String cropDay(int n) {
    return 'நாள் $n';
  }

  @override
  String stockedOn(String date) {
    return 'இருப்பு செய்த நாள் $date';
  }

  @override
  String get stockCount => 'இருப்பு எண்ணிக்கை';

  @override
  String get stockingDate => 'இருப்பு செய்த தேதி';

  @override
  String get noCrop => 'இந்தக் குளத்தில் பயிர் இல்லை';

  @override
  String get startCrop => 'பயிரைத் தொடங்கு';

  @override
  String get feedRecorded => 'பதிவான தீவனம்';

  @override
  String get deathsRecorded => 'பதிவான இறப்பு';

  @override
  String get last90days =>
      'இந்தப் போனில் உள்ள பதிவுகள் மட்டும்: அதிகபட்சம் கடந்த 90 நாள்.';

  @override
  String get growthMissing =>
      'எடை, உயிர்வாழ்வு, அறுவடை மதிப்பீட்டுக்கு மாதிரி எடை தேவை; அது பதிவாகவில்லை.';

  @override
  String get alertsTitle => 'எச்சரிக்கைகள்';

  @override
  String get noAlerts => 'திறந்த எச்சரிக்கை இல்லை';

  @override
  String get noAlertsBody =>
      'எச்சரிக்கைகள் அளவீடுகளிலிருந்து வருகின்றன. அளவிடாத குளத்திற்கு எச்சரிக்கை வராது.';

  @override
  String get acknowledge => 'பார்த்துவிட்டேன்';

  @override
  String get seen => 'பார்த்தது';

  @override
  String heldBack(String reason) {
    return 'நிறுத்தி வைக்கப்பட்டது: $reason';
  }

  @override
  String get alertOxygen => 'குறைந்த ஆக்சிஜன்';

  @override
  String get alertAmmonia => 'அதிக அம்மோனியா';

  @override
  String get alertPh => 'pH வரம்புக்கு வெளியே';

  @override
  String alertMeasured(String value, String limit) {
    return 'அளவு $value, வரம்பு $limit';
  }

  @override
  String get notificationsTitle => 'அறிவிப்புகள்';

  @override
  String get noNotifications => 'இன்னும் அறிவிப்பு இல்லை';

  @override
  String get unsentTitle => 'இன்னும் அனுப்பாதவை';

  @override
  String get unsentEmpty => 'அனைத்தும் அனுப்பப்பட்டது';

  @override
  String get sendAgain => 'மீண்டும் அனுப்பு';

  @override
  String get discard => 'நீக்கு';

  @override
  String get discardTitle => 'இந்தப் பதிவை நீக்கவா?';

  @override
  String get discardBody => 'இது இந்தப் போனில் மட்டுமே உள்ளது. மீட்க முடியாது.';

  @override
  String get kindLog => 'நீர் அளவீடு';

  @override
  String get kindFeeding => 'தீவனப் பதிவு';

  @override
  String get kindMortality => 'இறப்புப் பதிவு';

  @override
  String get kindPond => 'புதிய குளம்';

  @override
  String get kindCrop => 'புதிய பயிர்';

  @override
  String get kindVisit => 'கள வருகை';

  @override
  String get kindTask => 'பணி';

  @override
  String get kindPhoto => 'படம்';

  @override
  String get settingsTitle => 'அமைப்புகள்';

  @override
  String get language => 'மொழி';

  @override
  String get appearance => 'தோற்றம்';

  @override
  String get themeSystem => 'போனைப் போல';

  @override
  String get themeLight => 'ஒளி';

  @override
  String get themeDark => 'இருள்';

  @override
  String get pushOn => 'செயலி மூடியிருந்தாலும் எச்சரிக்கைகள் வரும்.';

  @override
  String get pushChecked =>
      'செயலி மூடியிருக்கும்போது சுமார் 15 நிமிடத்திற்கு ஒருமுறை பார்க்கும். உடனடி எச்சரிக்கை இந்தப் பதிப்பில் அமைக்கப்படவில்லை.';

  @override
  String get pushDenied =>
      'அணைக்கப்பட்டுள்ளது. இந்தப் போனில் எச்சரிக்கைகள் காட்டப்படாது.';

  @override
  String get allowNotifications => 'அறிவிப்புகளை அனுமதி';

  @override
  String get onDeviceAi => 'இந்தப் போனில் AI';

  @override
  String get aiDownloadable =>
      'ஆஃப்லைன் பதில்களுக்கு Gemini Nano-வைப் பதிவிறக்கலாம். Wi-Fi பயன்படுத்துங்கள்.';

  @override
  String get aiDownloading => 'Gemini Nano பதிவிறங்குகிறது.';

  @override
  String get aiUnavailable =>
      'இந்தப் போன் Gemini Nano-வை ஆதரிக்காது. ஆஃப்லைன் பதில்கள் உள்ளமைந்த வழிகாட்டியிலிருந்து வரும்.';

  @override
  String get download => 'பதிவிறக்கு';

  @override
  String get signOut => 'வெளியேறு';

  @override
  String get signOutTitle => 'வெளியேறவா?';

  @override
  String get signOutBody =>
      'பண்ணைத் தரவு இந்தப் போனிலிருந்து நீக்கப்படும். மீண்டும் உள்நுழையப் புதிய குறியீடு தேவை.';

  @override
  String signOutUnsent(int n) {
    return '$n பதிவுகள் இன்னும் அனுப்பப்படவில்லை. மீண்டும் உள்நுழையும் வரை இந்தப் போனில் இருக்கும்.';
  }

  @override
  String get helpTitle => 'குள வழிகாட்டி';

  @override
  String get helpNote =>
      'இணையம் இல்லாமலும் இயங்கும். இது பொது வழிகாட்டுதல்; உங்கள் குளத்தை அலுவலர் அறிவார்.';

  @override
  String get guideOxygenTitle => 'ஆக்சிஜன் குறைவு';

  @override
  String get guideOxygen =>
      'எல்லா ஏரேட்டர்களையும் உடனே இயக்குங்கள். ஆக்சிஜன் சீராகும் வரை தீவனத்தை நிறுத்துங்கள். சூரிய உதயத்திற்கு முன் ஆக்சிஜன் மிகக் குறைவாக இருக்கும்; அப்போது அளவீட்டைப் பாருங்கள். மேற்பரப்பில் மூச்சுத் திணறுவதும் கரையோரம் கூடுவதும் அவசர நிலை.';

  @override
  String get guideAmmoniaTitle => 'அம்மோனியா அதிகம்';

  @override
  String get guideAmmonia =>
      'தீவனத்தைக் குறைக்கவும்; உண்ணாத தீவனம் அம்மோனியாவாக மாறும். ஏரேட்டரைத் தொடர்ந்து இயக்குங்கள். pH, வெப்பநிலை உயரும்போது அம்மோனியா அதிகத் தீங்கு செய்யும். அதிக நீர் மாற்றத்திற்கு முன் அலுவலரிடம் கேளுங்கள்.';

  @override
  String get guideFeedTitle => 'எவ்வளவு தீவனம்';

  @override
  String get guideFeed =>
      'தீவனத் தட்டைப் பார்த்து முடிவு செய்யுங்கள். தட்டு காலியாக இருந்தால் சிறிது கூட்டலாம்; மீதமிருந்தால் குறைக்கவும். ஆக்சிஜன் குறைவாக இருக்கும்போதும் கனமழையிலும் தீவனம் போடாதீர்கள். சரியான அளவுக்கு மாதிரி எடை தேவை.';

  @override
  String get guideDeathsTitle => 'இறப்பு ஏற்படுகிறது';

  @override
  String get guideDeaths =>
      'முதலில் ஆக்சிஜன் அளவீட்டைப் பாருங்கள். இறந்தவற்றை எண்ணி அகற்றுங்கள். நீர், வலை, உயிரினங்களை வேறு குளத்திற்கு மாற்றாதீர்கள். ஆய்வகச் சோதனைக்குச் சிலவற்றைப் பனிக்கட்டியில் வைத்து, அன்றே அலுவலரை அழையுங்கள்.';

  @override
  String get guideWaterTitle => 'pH, உப்புத்தன்மை, மழை';

  @override
  String get guideWater =>
      'pH-ஐ அதிகாலையிலும் பிற்பகலிலும் பாருங்கள்; பெரிய மாற்றம் உயிரினங்களுக்கு அழுத்தம் தரும். கனமழை உப்புத்தன்மை, pH, வெப்பநிலையை விரைவாகக் குறைக்கும்; மழைக்குப் பின் அளவீடுகளைப் பார்த்து ஏரேட்டரை இயக்கத்தில் வையுங்கள்.';

  @override
  String get guideHarvestTitle => 'எப்போது அறுவடை';

  @override
  String get guideHarvest =>
      'மாதிரி எடை, அந்த அளவுக்கு வாங்குபவர் தரும் விலை, உயிரினங்களின் நலம் ஆகியவற்றைக் கொண்டு முடிவு செய்யுங்கள். இந்தச் செயலியில் சந்தை விலை இல்லை. மாதிரி எடுக்க அலுவலரின் உதவியைக் கேளுங்கள்.';

  @override
  String get guideTreatmentTitle => 'மருந்துகளும் இரசாயனங்களும்';

  @override
  String get guideTreatment =>
      'மருந்து அல்லது அளவை இந்தச் செயலி பரிந்துரைக்காது. தவறான மருந்து பயிரை அழிக்கும் அல்லது விற்க முடியாமல் செய்யும். விரிவாக்க அலுவலரிடம் அல்லது மீன் நல ஆய்வகத்திடம் கேளுங்கள்.';

  @override
  String localReading(String pond, String name, String value, String time) {
    return '$pond: $name $value, $time.';
  }

  @override
  String get localStale =>
      'இந்த அளவீடு பழையது; இப்போதைய நிலையைக் காட்டாது. சென்சார் இயங்குகிறதா என்று பாருங்கள்.';

  @override
  String get overviewNeeds => 'முதலில் கவனிக்க வேண்டியவை';

  @override
  String get overviewCalm =>
      'உள்ள அளவீடுகளின்படி எந்தக் குளமும் வரம்பை நெருங்கவில்லை.';

  @override
  String get countFarmers => 'விவசாயிகள்';

  @override
  String get countPonds => 'குளங்கள்';

  @override
  String get countVisitsToday => 'இன்றைய வருகைகள்';

  @override
  String get countOverdue => 'தாமதமான வருகைகள்';

  @override
  String get countTasks => 'நிலுவைப் பணிகள்';

  @override
  String get searchFarms => 'விவசாயி, குளம் அல்லது ஊரைத் தேடு';

  @override
  String get noMatches => 'பொருந்துவது எதுவும் இல்லை.';

  @override
  String get triageNote =>
      'மிக அவசரமானவை முதலில். சமீபத்திய அளவீடு இல்லாதவை, நன்றாக உள்ளவற்றுக்கு முன் வரும்.';

  @override
  String get planVisit => 'வருகை திட்டமிடு';

  @override
  String get visitWhen => 'தேதியும் நேரமும்';

  @override
  String get visitPurpose => 'நோக்கம்';

  @override
  String get visitPlanned => 'திட்டமிட்டது';

  @override
  String get visitOverdue => 'தாமதம்';

  @override
  String get visitCompleted => 'முடிந்தது';

  @override
  String get visitCancelled => 'ரத்து';

  @override
  String get completeVisit => 'வருகையை முடி';

  @override
  String get cancelVisit => 'வருகையை ரத்து செய்';

  @override
  String get observations => 'நீங்கள் கண்டது';

  @override
  String get recommendations => 'நீங்கள் கூறிய ஆலோசனை';

  @override
  String get followUp => 'அடுத்த வருகைத் தேதி';

  @override
  String get noVisits => 'திட்டமிட்ட வருகை இல்லை';

  @override
  String get noVisitsBody => 'குளத்தின் பக்கத்திலிருந்து திட்டமிடுங்கள்.';

  @override
  String get giveTask => 'பணி கொடு';

  @override
  String get taskKind => 'வகை';

  @override
  String get taskAeration => 'காற்றூட்டல்';

  @override
  String get taskFeeding => 'தீவனம்';

  @override
  String get taskWater => 'நீர் மாற்றம்';

  @override
  String get taskSampling => 'மாதிரி எடுத்தல்';

  @override
  String get taskOther => 'மற்றவை';

  @override
  String get instructions => 'விவசாயி செய்ய வேண்டியது';

  @override
  String dueBy(String date) {
    return '$date-க்குள்';
  }

  @override
  String get taskOpen => 'நிலுவை';

  @override
  String get taskDone => 'முடிந்தது';

  @override
  String get taskDeclined => 'செய்ய இயலவில்லை';

  @override
  String get tasksForPond => 'இந்தக் குளத்திற்கான பணிகள்';

  @override
  String version(String version) {
    return 'பதிப்பு $version';
  }

  @override
  String get aiAvailable =>
      'Gemini Nano தயார். ஆங்கிலத்தில் ஆஃப்லைன் பதில்களை எழுதும்.';

  @override
  String get alertRight => 'இந்த எச்சரிக்கை சரியா?';

  @override
  String get thanks => 'குறித்துக்கொண்டோம். எச்சரிக்கைகளை மேம்படுத்த உதவும்.';

  @override
  String get finishCrop => 'பயிர் அறுவடை முடிந்தது';

  @override
  String get finishCropTitle => 'இந்தப் பயிரை முடிக்கவா?';

  @override
  String get finishCropBody =>
      'இதன் பதிவுகள் பாதுகாக்கப்படும். பிறகு இந்தக் குளத்தில் புதிய பயிரைத் தொடங்கலாம்.';

  @override
  String get clear => 'அழி';

  @override
  String openAlerts(int n) {
    return 'திறந்த எச்சரிக்கைகள்: $n';
  }

  @override
  String legacyCount(int n) {
    return 'முந்தைய பதிப்பிலிருந்து $n, அனுப்பப்படவில்லை';
  }

  @override
  String legacyLeft(int n) {
    return 'இந்தச் செயலியின் முந்தைய பதிப்பிலிருந்து அனுப்பப்படாத பதிவுகள்: $n. அவை இந்தக் கணக்கில் இல்லாத குளங்களுக்கானவை. அவை இன்னும் இந்தப் போனில் உள்ளன.';
  }

  @override
  String get widgetName => 'என் குளம்';

  @override
  String get widgetDescription => 'உங்கள் குளத்தின் ஆக்சிஜனும் நிலையும்';

  @override
  String get widgetEmpty =>
      'உங்கள் குளத்தை இங்கே காண AquaVerse-ஐத் திறக்கவும்.';

  @override
  String get widgetAdd => 'என் குளத்தை முகப்புத் திரையில் காட்டு';

  @override
  String get widgetAddBody => 'செயலியைத் திறக்காமலே ஆக்சிஜனும் நிலையும்';

  @override
  String get batteryTitle => 'எச்சரிக்கைகள் தாமதமாக வரலாம்';

  @override
  String get batteryBody =>
      'பேட்டரி சேமிப்பு அவற்றைத் தாமதிக்கலாம். இங்கே தட்டி, பேட்டரி பகுதியில் பின்னணிச் செயல்பாட்டை அனுமதியுங்கள்.';

  @override
  String widgetOxygenLow(String limit) {
    return '$limit mg/L-ஐ விடக் குறைவு. ஏரேட்டரை இயக்குங்கள்; தீவனம் போடாதீர்கள்.';
  }

  @override
  String get widgetTemperature => 'நீர்';
}
