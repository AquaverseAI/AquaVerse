// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get tagline => 'सही फैसले, बेहतर फसल';

  @override
  String get getStarted => 'शुरू करें';

  @override
  String get continueBtn => 'आगे बढ़ें';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get save => 'सहेजें';

  @override
  String get retry => 'फिर कोशिश करें';

  @override
  String optional(String label) {
    return '$label (वैकल्पिक)';
  }

  @override
  String get yes => 'हाँ';

  @override
  String get no => 'नहीं';

  @override
  String get navToday => 'आज';

  @override
  String get navPonds => 'तालाब';

  @override
  String get navPhoto => 'फ़ोटो';

  @override
  String get navAsk => 'Aqua AI';

  @override
  String get navCrop => 'फसल';

  @override
  String get navOverview => 'सारांश';

  @override
  String get navFarms => 'फार्म';

  @override
  String get navTriage => 'प्राथमिकता';

  @override
  String get navVisits => 'दौरे';

  @override
  String get navAssistant => 'Aqua AI';

  @override
  String get welcomeTitle => 'तालाब की हालत पहले से जानें';

  @override
  String get welcomeBody =>
      'झींगा और मछली तालाबों के लिए माप, चेतावनी और सलाह। बिना इंटरनेट भी चलता है।';

  @override
  String get languageTitle => 'अपनी भाषा चुनें';

  @override
  String get languageNote => 'इसे बाद में सेटिंग्स में बदल सकते हैं।';

  @override
  String get introTitle => 'यह ऐप क्या करता है';

  @override
  String get intro1 =>
      'तालाब के सेंसर माप भेजते हैं। आपको बस पानी की फ़ोटो लेनी है; वह इस फ़ोन में रहती है और इंटरनेट मिलने पर भेजी जाती है।';

  @override
  String get intro2 =>
      'देखें कि किस तालाब पर पहले ध्यान देना है। हाल की माप न हो तो ऐप साफ़ बताता है।';

  @override
  String get intro3 =>
      'अपनी भाषा में बोलकर पूछें। जवाब आपके तालाब के रिकॉर्ड से ही आते हैं।';

  @override
  String get listen => 'सुनें';

  @override
  String get stopListening => 'रोकें';

  @override
  String get roleTitle => 'आप कौन हैं?';

  @override
  String get roleFarmer => 'किसान';

  @override
  String get roleFarmerHint => 'मैं अपने तालाब सँभालता हूँ';

  @override
  String get roleOfficer => 'विस्तार अधिकारी';

  @override
  String get roleOfficerHint => 'मैं किसानों से मिलकर सलाह देता हूँ';

  @override
  String get officerNote =>
      'अधिकारी खाते आपका विभाग बनाता है। उनके दर्ज नंबर से साइन इन करें।';

  @override
  String get phoneTitle => 'अपने मोबाइल नंबर से साइन इन करें';

  @override
  String get phoneLabel => 'मोबाइल नंबर';

  @override
  String get phoneNote => 'हम SMS से 6 अंकों का कोड भेजते हैं।';

  @override
  String get phoneInvalid =>
      '6, 7, 8 या 9 से शुरू होने वाला 10 अंकों का नंबर डालें।';

  @override
  String get sendCode => 'कोड भेजें';

  @override
  String get codeTitle => 'कोड डालें';

  @override
  String codeSentTo(String phone) {
    return '$phone पर भेजा गया';
  }

  @override
  String get codeWrong => 'कोड गलत है या उसकी समय सीमा खत्म हो गई।';

  @override
  String get verify => 'साइन इन करें';

  @override
  String get resend => 'नया कोड भेजें';

  @override
  String resendIn(int n) {
    return '$n सेकंड में नया कोड';
  }

  @override
  String get changeNumber => 'नंबर बदलें';

  @override
  String demoCode(String code) {
    return 'डेमो सर्वर, SMS नहीं भेजा गया। कोड: $code';
  }

  @override
  String get sessionExpired =>
      'आप साइन आउट हो गए। फिर साइन इन करें; इस फ़ोन में सहेजी जानकारी सुरक्षित है।';

  @override
  String get failOffline => 'कनेक्शन नहीं है। मोबाइल डेटा या Wi-Fi जाँचें।';

  @override
  String get failServer =>
      'सर्वर ने ठीक से जवाब नहीं दिया। कुछ मिनट बाद कोशिश करें।';

  @override
  String get failBusy => 'बहुत बार कोशिश हुई। थोड़ा रुककर फिर कोशिश करें।';

  @override
  String get failForbidden => 'इस खाते को इसकी अनुमति नहीं है।';

  @override
  String get failConflict => 'किसी और ने इसे पहले बदल दिया।';

  @override
  String get failInvalid => 'सर्वर ने यह जानकारी स्वीकार नहीं की।';

  @override
  String get failNotFound => 'यह अब मौजूद नहीं है।';

  @override
  String get profileTitle => 'आपके बारे में';

  @override
  String get profileWhy =>
      'आपका नाम और गाँव अधिकारी को दिखता है। ज़िले की चेतावनियाँ आपके ज़िले पर निर्भर हैं।';

  @override
  String get name => 'नाम';

  @override
  String get village => 'गाँव';

  @override
  String get district => 'ज़िला';

  @override
  String get required => 'इसे भरें।';

  @override
  String get restrictedTitle => 'यह खाता ऐप इस्तेमाल नहीं कर सकता';

  @override
  String get restrictedBody =>
      'यह ऐप किसानों और विस्तार अधिकारियों के लिए है। अपने खाते की भूमिका जाँचने के लिए विभाग से कहें।';

  @override
  String get statusGood => 'अच्छा';

  @override
  String get statusWatch => 'ध्यान दें';

  @override
  String get statusCritical => 'तुरंत करें';

  @override
  String get statusUnknown => 'पता नहीं';

  @override
  String get statusGoodLine => 'हाल की माप सीमा के भीतर हैं।';

  @override
  String get statusWatchLine =>
      'कोई माप सीमा के पास है या उसे पार कर चुका है। जल्द फिर जाँचें।';

  @override
  String get statusCriticalLine =>
      'कोई माप सुरक्षित सीमा पार कर गई है। तुरंत तालाब पर जाएँ।';

  @override
  String get statusUnknownLine =>
      'सेंसर की हाल की कोई माप नहीं है, इसलिए हालत पता नहीं है।';

  @override
  String get oxygen => 'ऑक्सीजन';

  @override
  String get ph => 'pH';

  @override
  String get temperature => 'पानी का तापमान';

  @override
  String get salinity => 'खारापन';

  @override
  String get ammonia => 'अमोनिया';

  @override
  String get turbidity => 'गंदलापन';

  @override
  String limitLabel(String value) {
    return 'सीमा $value';
  }

  @override
  String oxygenBelowLimit(String limit, String species) {
    return '$species के लिए $limit mg/L सीमा से कम। एरेटर चलाएँ और चारा न दें।';
  }

  @override
  String get justNow => 'अभी';

  @override
  String minutesAgo(int n) {
    return '$n मिनट पहले';
  }

  @override
  String hoursAgo(int n) {
    return '$n घंटे पहले';
  }

  @override
  String daysAgo(int n) {
    return '$n दिन पहले';
  }

  @override
  String get sourceManual => 'हाथ से दर्ज';

  @override
  String get sourceSensor => 'सेंसर';

  @override
  String get sourceImport => 'आयातित';

  @override
  String get sourceSimulated => 'नमूना डेटा';

  @override
  String get simulatedBanner => 'नमूना डेटा, असली तालाब की माप नहीं';

  @override
  String offlineSince(String time) {
    return 'ऑफ़लाइन। आखिरी अपडेट $time।';
  }

  @override
  String get offlineNever => 'ऑफ़लाइन। अभी कुछ भी डाउनलोड नहीं हुआ है।';

  @override
  String updatedAt(String time) {
    return 'अपडेट $time';
  }

  @override
  String get updating => 'अपडेट हो रहा है…';

  @override
  String get updateFailed => 'अपडेट नहीं हो सका। फिर कोशिश होगी।';

  @override
  String waitingCount(int n) {
    return '$n भेजना बाकी';
  }

  @override
  String refusedCount(int n) {
    return '$n स्वीकार नहीं हुए';
  }

  @override
  String get waiting => 'भेजना बाकी';

  @override
  String get refused => 'स्वीकार नहीं हुआ';

  @override
  String greeting(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get otherPonds => 'दूसरे तालाब';

  @override
  String get tasksTitle => 'आपके अधिकारी की ओर से';

  @override
  String get markDone => 'पूरा हुआ';

  @override
  String get cannotDo => 'यह नहीं कर सकता';

  @override
  String get adviceTitle => 'आपके ज़िले के लिए सलाह';

  @override
  String get noPonds => 'अभी कोई तालाब नहीं';

  @override
  String get noPondsBody => 'सेंसर की माप देखने के लिए अपना तालाब जोड़ें।';

  @override
  String get noPondsOfficer =>
      'आपको कोई तालाब नहीं सौंपा गया। विभाग से अपना ज़िला तय करने को कहें।';

  @override
  String get addPond => 'तालाब जोड़ें';

  @override
  String get pondName => 'तालाब का नाम';

  @override
  String get species => 'प्रजाति';

  @override
  String get speciesVannamei => 'वनामी झींगा';

  @override
  String get speciesTilapia => 'गिफ्ट तिलापिया';

  @override
  String get speciesMagur => 'मांगुर';

  @override
  String get areaHectares => 'क्षेत्रफल (हेक्टेयर)';

  @override
  String get depthMeters => 'गहराई (मीटर)';

  @override
  String get checkPond => 'पानी की फ़ोटो लें';

  @override
  String get readings => 'ताज़ा माप';

  @override
  String get notMeasured => 'मापा नहीं गया';

  @override
  String get oxygenChart => 'पिछले 3 दिनों की ऑक्सीजन';

  @override
  String get chartEmpty => 'पिछले 3 दिनों में ऑक्सीजन की माप नहीं।';

  @override
  String get forecastTitle => 'अगले 24 घंटों में सबसे कम ऑक्सीजन का अनुमान';

  @override
  String forecastRange(String low, String high, String time) {
    return '$low से $high mg/L, करीब $time';
  }

  @override
  String get forecastNote =>
      'इस तालाब की पिछली माप से बना अनुमान। यह मापने का विकल्प नहीं है।';

  @override
  String get forecastBelow =>
      'इस तालाब में ऑक्सीजन पहले से ही सामान्य से कम है, इसलिए पिछली माप नहीं बता सकतीं कि यह कितनी घटेगी। मापते रहें।';

  @override
  String get forecastNone => 'अनुमान नहीं है। और ऑक्सीजन माप या कनेक्शन चाहिए।';

  @override
  String get riskTitle => 'रोग तनाव का जोखिम';

  @override
  String get riskLow => 'कम';

  @override
  String get riskMedium => 'मध्यम';

  @override
  String get riskHigh => 'ज़्यादा';

  @override
  String get riskNone => 'हाल की माप के बिना अनुमान नहीं लग सकता।';

  @override
  String get riskNote => 'तालाब की माप से सर्वर के जोखिम मॉडल ने निकाला।';

  @override
  String get feed7d => 'चारा, पिछले 7 दिन';

  @override
  String get deaths7d => 'मौतें, पिछले 7 दिन';

  @override
  String get notRecorded => 'दर्ज नहीं';

  @override
  String get history => 'रिकॉर्ड';

  @override
  String get historyEmpty => 'अभी कुछ दर्ज नहीं है।';

  @override
  String get callFarmer => 'किसान को कॉल करें';

  @override
  String get callFailed => 'यह फ़ोन कॉल नहीं कर सका।';

  @override
  String get photoTitle => 'पानी की फ़ोटो';

  @override
  String get choosePond => 'कौन सा तालाब?';

  @override
  String get pond => 'तालाब';

  @override
  String get sectionFeed => 'चारा';

  @override
  String get sectionDeaths => 'मौतें';

  @override
  String get tray => 'चेक ट्रे';

  @override
  String get trayEmpty => 'खाली';

  @override
  String get trayPartial => 'कुछ बचा';

  @override
  String get trayFull => 'नहीं खाया';

  @override
  String get notes => 'नोट';

  @override
  String get takePhoto => 'फ़ोटो लें';

  @override
  String get takeAgain => 'फिर से लें';

  @override
  String get sendPhoto => 'फ़ोटो भेजें';

  @override
  String get photoNote =>
      'फ़ोटो उस समय की सेंसर माप के साथ रखी जाती है; आप और आपके अधिकारी देख सकते हैं। ऐप फ़ोटो से पानी का आकलन नहीं करता।';

  @override
  String get photosTitle => 'पानी की फ़ोटो';

  @override
  String get photosEmpty => 'अभी कोई फ़ोटो नहीं है।';

  @override
  String get photosFailed => 'भेजी गई फ़ोटो नहीं खुलीं। इंटरनेट चाहिए।';

  @override
  String get photoNoReadings => 'उस समय की कोई सेंसर माप नहीं है।';

  @override
  String get photoFailed => 'फ़ोटो नहीं खुल सकी।';

  @override
  String get savedOnPhone =>
      'इस फ़ोन में सहेजा गया। कनेक्शन मिलने पर भेजा जाएगा।';

  @override
  String outOfRange(String min, String max) {
    return '$min और $max के बीच होना चाहिए।';
  }

  @override
  String get numberInvalid => 'एक संख्या डालें।';

  @override
  String get askTitle => 'Aqua AI';

  @override
  String get askHint => 'सवाल लिखें';

  @override
  String get askSend => 'पूछें';

  @override
  String get askTapToSpeak => 'दबाकर बोलें';

  @override
  String get listening => 'सुन रहा है…';

  @override
  String get thinking => 'रिकॉर्ड देख रहा है…';

  @override
  String get askOxygen => 'क्या आज रात ऑक्सीजन ठीक रहेगी?';

  @override
  String get askFeed => 'आज कितना चारा दूँ?';

  @override
  String get askDeaths => 'जीव मर रहे हैं। क्या करूँ?';

  @override
  String get askAmmonia => 'क्या अमोनिया ज़्यादा है?';

  @override
  String get allPonds => 'सामान्य सवाल';

  @override
  String get fromRecords => 'तालाब के रिकॉर्ड से';

  @override
  String get fromPhone => 'इसी फ़ोन पर, सहेजे रिकॉर्ड और अंदर की गाइड से';

  @override
  String get fromNano => 'इस फ़ोन के Gemini Nano ने लिखा';

  @override
  String get fromAqua => 'तालाब के रिकॉर्ड से Aqua AI ने लिखा। गलत हो सकता है।';

  @override
  String missingData(String list) {
    return 'मापा नहीं गया: $list';
  }

  @override
  String get contactOfficer => 'इस बारे में अपने विस्तार अधिकारी से बात करें।';

  @override
  String get sttUnavailable =>
      'इस फ़ोन पर इस भाषा में आवाज़ से लिखना उपलब्ध नहीं है। सवाल लिखें।';

  @override
  String get micRefused =>
      'AquaVerse को माइक्रोफ़ोन की अनुमति नहीं है। फ़ोन की सेटिंग में अनुमति दें, या लिखें।';

  @override
  String get ttsUnavailable =>
      'इस भाषा की आवाज़ इस फ़ोन में नहीं है। फ़ोन की text-to-speech सेटिंग में इंस्टॉल करें।';

  @override
  String cropDay(int n) {
    return 'दिन $n';
  }

  @override
  String stockedOn(String date) {
    return '$date को डाला गया';
  }

  @override
  String get stockCount => 'डाली गई संख्या';

  @override
  String get stockingDate => 'डालने की तारीख';

  @override
  String get noCrop => 'इस तालाब में कोई फसल नहीं';

  @override
  String get startCrop => 'फसल शुरू करें';

  @override
  String get feedRecorded => 'दर्ज चारा';

  @override
  String get deathsRecorded => 'दर्ज मौतें';

  @override
  String get last90days => 'केवल इस फ़ोन के रिकॉर्ड: अधिकतम पिछले 90 दिन।';

  @override
  String get growthMissing =>
      'वज़न, जीवित दर और कटाई के अनुमान के लिए नमूना वज़न चाहिए, जो दर्ज नहीं है।';

  @override
  String get alertsTitle => 'चेतावनियाँ';

  @override
  String get noAlerts => 'कोई खुली चेतावनी नहीं';

  @override
  String get noAlertsBody =>
      'चेतावनी माप से आती है। जो तालाब मापा नहीं गया, उसकी चेतावनी नहीं आएगी।';

  @override
  String get acknowledge => 'मैंने देख लिया';

  @override
  String get seen => 'देखा गया';

  @override
  String heldBack(String reason) {
    return 'रोकी गई: $reason';
  }

  @override
  String get alertOxygen => 'कम ऑक्सीजन';

  @override
  String get alertAmmonia => 'ज़्यादा अमोनिया';

  @override
  String get alertPh => 'pH सीमा से बाहर';

  @override
  String alertMeasured(String value, String limit) {
    return 'माप $value, सीमा $limit';
  }

  @override
  String get notificationsTitle => 'सूचनाएँ';

  @override
  String get noNotifications => 'अभी कोई सूचना नहीं';

  @override
  String get unsentTitle => 'अभी नहीं भेजे';

  @override
  String get unsentEmpty => 'सब भेज दिया गया';

  @override
  String get sendAgain => 'फिर भेजें';

  @override
  String get discard => 'हटाएँ';

  @override
  String get discardTitle => 'यह जानकारी हटाएँ?';

  @override
  String get discardBody => 'यह केवल इस फ़ोन में है। वापस नहीं लाई जा सकती।';

  @override
  String get kindLog => 'पानी की माप';

  @override
  String get kindFeeding => 'चारा';

  @override
  String get kindMortality => 'मौतों की गिनती';

  @override
  String get kindPond => 'नया तालाब';

  @override
  String get kindCrop => 'नई फसल';

  @override
  String get kindVisit => 'फील्ड दौरा';

  @override
  String get kindTask => 'काम';

  @override
  String get kindPhoto => 'फ़ोटो';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get language => 'भाषा';

  @override
  String get appearance => 'रूप';

  @override
  String get themeSystem => 'फ़ोन जैसा';

  @override
  String get themeLight => 'हल्का';

  @override
  String get themeDark => 'गहरा';

  @override
  String get pushOn => 'ऐप बंद होने पर भी चेतावनी आएगी।';

  @override
  String get pushChecked =>
      'ऐप बंद होने पर करीब हर 15 मिनट में जाँच होती है। तुरंत चेतावनी इस बिल्ड में नहीं है।';

  @override
  String get pushDenied => 'बंद है। इस फ़ोन पर चेतावनी नहीं दिखेगी।';

  @override
  String get allowNotifications => 'सूचनाओं की अनुमति दें';

  @override
  String get onDeviceAi => 'इस फ़ोन पर AI';

  @override
  String get aiDownloadable =>
      'ऑफ़लाइन जवाबों के लिए Gemini Nano डाउनलोड कर सकते हैं। Wi-Fi इस्तेमाल करें।';

  @override
  String get aiDownloading => 'Gemini Nano डाउनलोड हो रहा है।';

  @override
  String get aiUnavailable =>
      'यह फ़ोन Gemini Nano नहीं चलाता। ऑफ़लाइन जवाब अंदर की गाइड से आते हैं।';

  @override
  String get download => 'डाउनलोड';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get signOutTitle => 'साइन आउट करें?';

  @override
  String get signOutBody =>
      'फार्म का डेटा इस फ़ोन से हट जाएगा। फिर साइन इन के लिए नया कोड चाहिए।';

  @override
  String signOutUnsent(int n) {
    return '$n जानकारियाँ अभी नहीं भेजी गईं। दोबारा साइन इन करने तक इसी फ़ोन में रहेंगी।';
  }

  @override
  String get helpTitle => 'तालाब गाइड';

  @override
  String get helpNote =>
      'बिना इंटरनेट चलता है। यह सामान्य मार्गदर्शन है; आपका अधिकारी आपके तालाब को जानता है।';

  @override
  String get guideOxygenTitle => 'ऑक्सीजन कम है';

  @override
  String get guideOxygen =>
      'सभी एरेटर तुरंत चलाएँ। ऑक्सीजन सुधरने तक चारा रोक दें। सूर्योदय से ठीक पहले ऑक्सीजन सबसे कम होती है, तब माप देखें। सतह पर हाँफना या किनारे भीड़ लगाना आपात स्थिति है।';

  @override
  String get guideAmmoniaTitle => 'अमोनिया ज़्यादा है';

  @override
  String get guideAmmonia =>
      'चारा घटाएँ, क्योंकि बचा चारा अमोनिया बनता है। एरेटर चलाते रहें। pH और तापमान ज़्यादा होने पर अमोनिया अधिक नुकसान करता है। ज़्यादा पानी बदलने से पहले अधिकारी से पूछें।';

  @override
  String get guideFeedTitle => 'कितना चारा';

  @override
  String get guideFeed =>
      'चेक ट्रे देखकर तय करें। ट्रे खाली हो तो थोड़ा बढ़ा सकते हैं; चारा बचे तो घटाएँ। ऑक्सीजन कम हो या तेज़ बारिश हो तो चारा न दें। सही मात्रा के लिए नमूना वज़न चाहिए।';

  @override
  String get guideDeathsTitle => 'जीव मर रहे हैं';

  @override
  String get guideDeaths =>
      'पहले ऑक्सीजन की माप देखें। मरे जीव गिनें और हटाएँ। पानी, जाल या जीव दूसरे तालाब में न ले जाएँ। लैब जाँच के लिए कुछ ताज़े नमूने बर्फ पर रखें और उसी दिन अधिकारी को बुलाएँ।';

  @override
  String get guideWaterTitle => 'pH, खारापन और बारिश';

  @override
  String get guideWater =>
      'pH सुबह-सुबह और फिर दोपहर बाद देखें; बड़ा अंतर जीवों पर दबाव डालता है। तेज़ बारिश खारापन, pH और तापमान जल्दी घटाती है, इसलिए बारिश के बाद माप देखें और एरेटर चालू रखें।';

  @override
  String get guideHarvestTitle => 'कटाई कब करें';

  @override
  String get guideHarvest =>
      'नमूना वज़न, उस आकार पर खरीदार का दाम और जीवों की सेहत देखकर तय करें। इस ऐप में बाज़ार भाव नहीं हैं। नमूना लेने में अधिकारी की मदद लें।';

  @override
  String get guideTreatmentTitle => 'दवाएँ और रसायन';

  @override
  String get guideTreatment =>
      'ऐप दवा या खुराक नहीं बताता। गलत दवा फसल मार सकती है या बेचने लायक नहीं छोड़ती। विस्तार अधिकारी या मछली स्वास्थ्य लैब से पूछें।';

  @override
  String localReading(String pond, String name, String value, String time) {
    return '$pond: $name $value, $time।';
  }

  @override
  String get localStale =>
      'यह माप पुरानी है; अभी की हालत नहीं बताती। देखें कि सेंसर चल रहा है।';

  @override
  String get overviewNeeds => 'पहले ध्यान दें';

  @override
  String get overviewCalm =>
      'मौजूद माप के अनुसार कोई तालाब सीमा के पास नहीं है।';

  @override
  String get countFarmers => 'किसान';

  @override
  String get countPonds => 'तालाब';

  @override
  String get countVisitsToday => 'आज के दौरे';

  @override
  String get countOverdue => 'बकाया दौरे';

  @override
  String get countTasks => 'बाकी काम';

  @override
  String get searchFarms => 'किसान, तालाब या गाँव खोजें';

  @override
  String get noMatches => 'कोई मेल नहीं मिला।';

  @override
  String get triageNote =>
      'सबसे ज़रूरी पहले। बिना हाल की माप वाले तालाब, अच्छे तालाबों से पहले आते हैं।';

  @override
  String get planVisit => 'दौरा तय करें';

  @override
  String get visitWhen => 'तारीख और समय';

  @override
  String get visitPurpose => 'उद्देश्य';

  @override
  String get visitPlanned => 'तय';

  @override
  String get visitOverdue => 'बकाया';

  @override
  String get visitCompleted => 'पूरा';

  @override
  String get visitCancelled => 'रद्द';

  @override
  String get completeVisit => 'दौरा पूरा करें';

  @override
  String get cancelVisit => 'दौरा रद्द करें';

  @override
  String get observations => 'आपने क्या देखा';

  @override
  String get recommendations => 'आपने क्या सलाह दी';

  @override
  String get followUp => 'अगली तारीख';

  @override
  String get noVisits => 'कोई दौरा तय नहीं';

  @override
  String get noVisitsBody => 'तालाब के पेज से तय करें।';

  @override
  String get giveTask => 'काम दें';

  @override
  String get taskKind => 'प्रकार';

  @override
  String get taskAeration => 'एरेशन';

  @override
  String get taskFeeding => 'चारा';

  @override
  String get taskWater => 'पानी बदलना';

  @override
  String get taskSampling => 'नमूना लेना';

  @override
  String get taskOther => 'अन्य';

  @override
  String get instructions => 'किसान को क्या करना है';

  @override
  String dueBy(String date) {
    return '$date तक';
  }

  @override
  String get taskOpen => 'बाकी';

  @override
  String get taskDone => 'पूरा';

  @override
  String get taskDeclined => 'नहीं हो सका';

  @override
  String get tasksForPond => 'इस तालाब के काम';

  @override
  String version(String version) {
    return 'संस्करण $version';
  }

  @override
  String get aiAvailable =>
      'Gemini Nano तैयार है। ऑफ़लाइन जवाब अंग्रेज़ी में लिखता है।';

  @override
  String get alertRight => 'क्या यह चेतावनी सही थी?';

  @override
  String get thanks => 'दर्ज किया। इससे चेतावनियाँ बेहतर होंगी।';

  @override
  String get finishCrop => 'फसल कट गई';

  @override
  String get finishCropTitle => 'यह फसल खत्म करें?';

  @override
  String get finishCropBody =>
      'इसके रिकॉर्ड रहेंगे। बाद में इस तालाब में नई फसल शुरू कर सकते हैं।';

  @override
  String get clear => 'हटाएँ';

  @override
  String openAlerts(int n) {
    return 'खुली चेतावनियाँ: $n';
  }

  @override
  String legacyCount(int n) {
    return 'पुराने संस्करण से $n, नहीं भेजी गईं';
  }

  @override
  String legacyLeft(int n) {
    return 'इस ऐप के पुराने संस्करण की बिना भेजी जानकारियाँ: $n. वे उन तालाबों की हैं जो इस खाते में नहीं हैं। वे अभी भी इस फ़ोन में हैं।';
  }

  @override
  String get widgetName => 'मेरा तालाब';

  @override
  String get widgetDescription => 'आपके तालाब की ऑक्सीजन और हालत';

  @override
  String get widgetEmpty => 'अपना तालाब यहाँ देखने के लिए AquaVerse खोलें।';

  @override
  String get widgetAdd => 'मेरा तालाब होम स्क्रीन पर दिखाएँ';

  @override
  String get widgetAddBody => 'ऐप खोले बिना ऑक्सीजन और हालत';

  @override
  String get batteryTitle => 'चेतावनी देर से आ सकती है';

  @override
  String get batteryBody =>
      'बैटरी सेवर इन्हें रोक सकता है। यहाँ दबाएँ, बैटरी खोलें और बैकग्राउंड गतिविधि की अनुमति दें।';

  @override
  String widgetOxygenLow(String limit) {
    return '$limit mg/L से कम। एरेटर चलाएँ; चारा न दें।';
  }

  @override
  String get widgetTemperature => 'पानी';
}
