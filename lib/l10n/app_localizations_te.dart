// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Telugu (`te`).
class AppLocalizationsTe extends AppLocalizations {
  AppLocalizationsTe([String locale = 'te']) : super(locale);

  @override
  String get tagline => 'మంచి నిర్ణయాలు, మంచి పంట';

  @override
  String get getStarted => 'ప్రారంభించండి';

  @override
  String get continueBtn => 'కొనసాగించండి';

  @override
  String get cancel => 'రద్దు చేయండి';

  @override
  String get save => 'సేవ్ చేయండి';

  @override
  String get retry => 'మళ్లీ ప్రయత్నించండి';

  @override
  String optional(String label) {
    return '$label (ఐచ్ఛికం)';
  }

  @override
  String get yes => 'అవును';

  @override
  String get no => 'కాదు';

  @override
  String get navToday => 'ఈ రోజు';

  @override
  String get navPonds => 'చెరువు';

  @override
  String get navPhoto => 'ఫోటో';

  @override
  String get navAsk => 'Aqua AI';

  @override
  String get navCrop => 'పంట';

  @override
  String get navOverview => 'అవలోకనం';

  @override
  String get navFarms => 'పొలాలు';

  @override
  String get navTriage => 'ప్రాధాన్యత';

  @override
  String get navVisits => 'సందర్శనలు';

  @override
  String get navAssistant => 'Aqua AI';

  @override
  String get welcomeTitle => 'చెరువు పరిస్థితిని ముందే తెలుసుకోండి';

  @override
  String get welcomeBody =>
      'రొయ్యలు, చేపల చెరువులకు కొలతలు, హెచ్చరికలు, సలహాలు. ఇంటర్నెట్ లేకున్నా పనిచేస్తుంది.';

  @override
  String get languageTitle => 'మీ భాషను ఎంచుకోండి';

  @override
  String get languageNote => 'దీన్ని తర్వాత సెట్టింగ్‌లలో మార్చవచ్చు.';

  @override
  String get introTitle => 'ఈ యాప్ ఏమి చేస్తుంది';

  @override
  String get intro1 =>
      'చెరువులోని సెన్సార్లు కొలతలను పంపుతాయి. మీరు నీటి ఫోటో తీస్తే చాలు; అది ఈ ఫోన్‌లో ఉండి, ఇంటర్నెట్ వచ్చినప్పుడు పంపబడుతుంది.';

  @override
  String get intro2 =>
      'ముందుగా ఏ చెరువును చూడాలో తెలుసుకోండి. ఇటీవలి కొలత లేకపోతే యాప్ అదే చెబుతుంది.';

  @override
  String get intro3 =>
      'మీ భాషలో మాట్లాడి అడగండి. సమాధానాలు మీ చెరువు రికార్డుల నుండే వస్తాయి.';

  @override
  String get listen => 'వినండి';

  @override
  String get stopListening => 'ఆపండి';

  @override
  String get roleTitle => 'మీరు ఎవరు?';

  @override
  String get roleFarmer => 'రైతు';

  @override
  String get roleFarmerHint => 'నా చెరువులను నేనే చూసుకుంటాను';

  @override
  String get roleOfficer => 'విస్తరణ అధికారి';

  @override
  String get roleOfficerHint => 'రైతులను సందర్శించి సలహా ఇస్తాను';

  @override
  String get officerNote =>
      'అధికారి ఖాతాలను మీ శాఖ ఏర్పాటు చేస్తుంది. వారు నమోదు చేసిన నంబర్‌తో సైన్ ఇన్ చేయండి.';

  @override
  String get phoneTitle => 'మీ మొబైల్ నంబర్‌తో సైన్ ఇన్ చేయండి';

  @override
  String get phoneLabel => 'మొబైల్ నంబర్';

  @override
  String get phoneNote => 'SMS ద్వారా 6 అంకెల కోడ్ పంపుతాము.';

  @override
  String get phoneInvalid =>
      '6, 7, 8 లేదా 9తో మొదలయ్యే 10 అంకెల నంబర్ నమోదు చేయండి.';

  @override
  String get sendCode => 'కోడ్ పంపండి';

  @override
  String get codeTitle => 'కోడ్ నమోదు చేయండి';

  @override
  String codeSentTo(String phone) {
    return '$phoneకు పంపబడింది';
  }

  @override
  String get codeWrong => 'ఆ కోడ్ తప్పు లేదా గడువు ముగిసింది.';

  @override
  String get verify => 'సైన్ ఇన్';

  @override
  String get resend => 'కొత్త కోడ్ పంపండి';

  @override
  String resendIn(int n) {
    return '$n సెకన్లలో కొత్త కోడ్';
  }

  @override
  String get changeNumber => 'నంబర్ మార్చండి';

  @override
  String demoCode(String code) {
    return 'డెమో సర్వర్, SMS పంపలేదు. కోడ్: $code';
  }

  @override
  String get sessionExpired =>
      'మీరు సైన్ అవుట్ అయ్యారు. మళ్లీ సైన్ ఇన్ చేయండి; ఈ ఫోన్‌లోని నమోదులు అలాగే ఉన్నాయి.';

  @override
  String get failOffline => 'కనెక్షన్ లేదు. మొబైల్ డేటా లేదా Wi-Fi చూడండి.';

  @override
  String get failServer =>
      'సర్వర్ సరిగా స్పందించలేదు. కొన్ని నిమిషాల్లో మళ్లీ ప్రయత్నించండి.';

  @override
  String get failBusy =>
      'చాలాసార్లు ప్రయత్నించారు. కొద్దిసేపు ఆగి ప్రయత్నించండి.';

  @override
  String get failForbidden => 'ఈ ఖాతాకు అనుమతి లేదు.';

  @override
  String get failConflict => 'మరొకరు దీన్ని ముందే మార్చారు.';

  @override
  String get failInvalid => 'సర్వర్ ఈ వివరాలను అంగీకరించలేదు.';

  @override
  String get failNotFound => 'ఇది ఇప్పుడు లేదు.';

  @override
  String get profileTitle => 'మీ గురించి';

  @override
  String get profileWhy =>
      'మీ పేరు, గ్రామం అధికారికి కనిపిస్తాయి. జిల్లా హెచ్చరికలు మీ జిల్లాపై ఆధారపడతాయి.';

  @override
  String get name => 'పేరు';

  @override
  String get village => 'గ్రామం';

  @override
  String get district => 'జిల్లా';

  @override
  String get required => 'దీన్ని నింపండి.';

  @override
  String get restrictedTitle => 'ఈ ఖాతా యాప్‌ను వాడలేదు';

  @override
  String get restrictedBody =>
      'ఈ యాప్ రైతులు, విస్తరణ అధికారుల కోసం. మీ ఖాతా పాత్రను పరిశీలించమని మీ శాఖను అడగండి.';

  @override
  String get statusGood => 'బాగుంది';

  @override
  String get statusWatch => 'గమనించండి';

  @override
  String get statusCritical => 'వెంటనే చర్య';

  @override
  String get statusUnknown => 'తెలియదు';

  @override
  String get statusGoodLine => 'ఇటీవలి కొలతలు పరిమితుల్లో ఉన్నాయి.';

  @override
  String get statusWatchLine =>
      'ఒక కొలత పరిమితికి దగ్గరగా ఉంది లేదా దాటింది. త్వరలో మళ్లీ చూడండి.';

  @override
  String get statusCriticalLine =>
      'ఒక కొలత సురక్షిత పరిమితి దాటింది. వెంటనే చెరువుకు వెళ్లండి.';

  @override
  String get statusUnknownLine =>
      'ఇటీవలి సెన్సార్ కొలత లేదు, అందుకే పరిస్థితి తెలియదు.';

  @override
  String get oxygen => 'ఆక్సిజన్';

  @override
  String get ph => 'pH';

  @override
  String get temperature => 'నీటి ఉష్ణోగ్రత';

  @override
  String get salinity => 'ఉప్పదనం';

  @override
  String get ammonia => 'అమ్మోనియా';

  @override
  String get turbidity => 'మడ్డితనం';

  @override
  String limitLabel(String value) {
    return 'పరిమితి $value';
  }

  @override
  String oxygenBelowLimit(String limit, String species) {
    return '$speciesకు $limit mg/L పరిమితి కంటే తక్కువ. ఏరేటర్లు నడపండి, మేత వేయకండి.';
  }

  @override
  String get justNow => 'ఇప్పుడే';

  @override
  String minutesAgo(int n) {
    return '$n నిమిషాల క్రితం';
  }

  @override
  String hoursAgo(int n) {
    return '$n గంటల క్రితం';
  }

  @override
  String daysAgo(int n) {
    return '$n రోజుల క్రితం';
  }

  @override
  String get sourceManual => 'చేతితో నమోదు';

  @override
  String get sourceSensor => 'సెన్సార్';

  @override
  String get sourceImport => 'దిగుమతి';

  @override
  String get sourceSimulated => 'నమూనా డేటా';

  @override
  String get simulatedBanner => 'నమూనా డేటా, నిజమైన చెరువు కొలతలు కావు';

  @override
  String offlineSince(String time) {
    return 'ఆఫ్‌లైన్. చివరి నవీకరణ $time.';
  }

  @override
  String get offlineNever => 'ఆఫ్‌లైన్. ఇంకా ఏదీ డౌన్‌లోడ్ కాలేదు.';

  @override
  String updatedAt(String time) {
    return 'నవీకరించబడింది $time';
  }

  @override
  String get updating => 'నవీకరిస్తోంది…';

  @override
  String get updateFailed => 'నవీకరించలేకపోయింది. మళ్లీ ప్రయత్నిస్తుంది.';

  @override
  String waitingCount(int n) {
    return '$n పంపడానికి వేచి ఉన్నాయి';
  }

  @override
  String refusedCount(int n) {
    return '$n అంగీకరించలేదు';
  }

  @override
  String get waiting => 'పంపడానికి వేచి ఉంది';

  @override
  String get refused => 'అంగీకరించలేదు';

  @override
  String greeting(String name) {
    return 'నమస్కారం, $name';
  }

  @override
  String get otherPonds => 'ఇతర చెరువులు';

  @override
  String get tasksTitle => 'మీ అధికారి నుండి';

  @override
  String get markDone => 'పూర్తయినట్లు గుర్తించండి';

  @override
  String get cannotDo => 'ఇది చేయలేను';

  @override
  String get adviceTitle => 'మీ జిల్లాకు సలహా';

  @override
  String get noPonds => 'ఇంకా చెరువు లేదు';

  @override
  String get noPondsBody => 'సెన్సార్ కొలతలు చూడటానికి మీ చెరువును జోడించండి.';

  @override
  String get noPondsOfficer =>
      'మీకు చెరువులు కేటాయించలేదు. మీ జిల్లాను ఏర్పాటు చేయమని శాఖను అడగండి.';

  @override
  String get addPond => 'చెరువు జోడించండి';

  @override
  String get pondName => 'చెరువు పేరు';

  @override
  String get species => 'జాతి';

  @override
  String get speciesVannamei => 'వనామీ రొయ్య';

  @override
  String get speciesTilapia => 'గిఫ్ట్ తిలాపియా';

  @override
  String get speciesMagur => 'మాగూర్';

  @override
  String get areaHectares => 'విస్తీర్ణం (హెక్టార్లు)';

  @override
  String get depthMeters => 'లోతు (మీటర్లు)';

  @override
  String get checkPond => 'నీటి ఫోటో తీయండి';

  @override
  String get readings => 'తాజా కొలతలు';

  @override
  String get notMeasured => 'కొలవలేదు';

  @override
  String get oxygenChart => 'గత 3 రోజుల ఆక్సిజన్';

  @override
  String get chartEmpty => 'గత 3 రోజుల్లో ఆక్సిజన్ కొలతలు లేవు.';

  @override
  String get forecastTitle => 'వచ్చే 24 గంటల్లో అంచనా కనిష్ఠ ఆక్సిజన్';

  @override
  String forecastRange(String low, String high, String time) {
    return '$low నుండి $high mg/L, సుమారు $time';
  }

  @override
  String get forecastNote =>
      'ఈ చెరువు గత కొలతల ఆధారంగా అంచనా. కొలవడానికి ప్రత్యామ్నాయం కాదు.';

  @override
  String get forecastBelow =>
      'ఈ చెరువులో ఆక్సిజన్ ఇప్పటికే సాధారణం కంటే తక్కువగా ఉంది. కాబట్టి అది ఎంత తగ్గుతుందో గత కొలతలు చెప్పలేవు. కొలుస్తూ ఉండండి.';

  @override
  String get forecastNone =>
      'అంచనా లేదు. మరిన్ని ఆక్సిజన్ కొలతలు లేదా కనెక్షన్ కావాలి.';

  @override
  String get riskTitle => 'వ్యాధి ఒత్తిడి ప్రమాదం';

  @override
  String get riskLow => 'తక్కువ';

  @override
  String get riskMedium => 'మధ్యస్థం';

  @override
  String get riskHigh => 'ఎక్కువ';

  @override
  String get riskNone => 'ఇటీవలి కొలతలు లేకుండా అంచనా వేయలేము.';

  @override
  String get riskNote =>
      'చెరువు కొలతల నుండి సర్వర్‌లోని ప్రమాద మోడల్ లెక్కించింది.';

  @override
  String get feed7d => 'మేత, గత 7 రోజులు';

  @override
  String get deaths7d => 'మరణాలు, గత 7 రోజులు';

  @override
  String get notRecorded => 'నమోదు లేదు';

  @override
  String get history => 'రికార్డులు';

  @override
  String get historyEmpty => 'ఇంకా ఏమీ నమోదు కాలేదు.';

  @override
  String get callFarmer => 'రైతుకు కాల్ చేయండి';

  @override
  String get callFailed => 'ఈ ఫోన్ కాల్ చేయలేదు.';

  @override
  String get photoTitle => 'నీటి ఫోటో';

  @override
  String get choosePond => 'ఏ చెరువు?';

  @override
  String get pond => 'చెరువు';

  @override
  String get sectionFeed => 'మేత';

  @override
  String get sectionDeaths => 'మరణాలు';

  @override
  String get tray => 'చెక్ ట్రే';

  @override
  String get trayEmpty => 'ఖాళీ';

  @override
  String get trayPartial => 'కొంత మిగిలింది';

  @override
  String get trayFull => 'తినలేదు';

  @override
  String get notes => 'గమనికలు';

  @override
  String get takePhoto => 'ఫోటో తీయండి';

  @override
  String get takeAgain => 'మళ్లీ తీయండి';

  @override
  String get sendPhoto => 'ఫోటో పంపండి';

  @override
  String get photoNote =>
      'ఆ సమయంలోని సెన్సార్ కొలతలతో పాటు ఫోటో ఉంచబడుతుంది; మీరు, మీ అధికారి చూడవచ్చు. ఫోటోను బట్టి యాప్ నీటిని అంచనా వేయదు.';

  @override
  String get photosTitle => 'నీటి ఫోటోలు';

  @override
  String get photosEmpty => 'ఇంకా ఫోటోలు లేవు.';

  @override
  String get photosFailed => 'పంపిన ఫోటోలు తెరవలేకపోయాం. ఇంటర్నెట్ కావాలి.';

  @override
  String get photoNoReadings => 'ఆ సమయంలో సెన్సార్ కొలత లేదు.';

  @override
  String get photoFailed => 'ఫోటోను తెరవలేకపోయాం.';

  @override
  String get savedOnPhone =>
      'ఈ ఫోన్‌లో సేవ్ అయింది. కనెక్షన్ ఉన్నప్పుడు పంపబడుతుంది.';

  @override
  String outOfRange(String min, String max) {
    return '$min నుండి $max మధ్య ఉండాలి.';
  }

  @override
  String get numberInvalid => 'ఒక సంఖ్య నమోదు చేయండి.';

  @override
  String get askTitle => 'Aqua AI';

  @override
  String get askHint => 'ప్రశ్న టైప్ చేయండి';

  @override
  String get askSend => 'అడగండి';

  @override
  String get askTapToSpeak => 'నొక్కి మాట్లాడండి';

  @override
  String get listening => 'వింటోంది…';

  @override
  String get thinking => 'రికార్డులు చూస్తోంది…';

  @override
  String get askOxygen => 'ఈ రాత్రి ఆక్సిజన్ సరిపోతుందా?';

  @override
  String get askFeed => 'ఈ రోజు ఎంత మేత వేయాలి?';

  @override
  String get askDeaths => 'జీవులు చనిపోతున్నాయి. ఏం చేయాలి?';

  @override
  String get askAmmonia => 'అమ్మోనియా ఎక్కువగా ఉందా?';

  @override
  String get allPonds => 'సాధారణ ప్రశ్న';

  @override
  String get fromRecords => 'చెరువు రికార్డుల నుండి';

  @override
  String get fromPhone =>
      'ఈ ఫోన్‌లోనే, సేవ్ చేసిన రికార్డులు, అంతర్గత గైడ్ నుండి';

  @override
  String get fromNano => 'ఈ ఫోన్‌లోని Gemini Nano రాసింది';

  @override
  String get fromAqua =>
      'చెరువు రికార్డుల నుండి Aqua AI రాసింది. తప్పు కావచ్చు.';

  @override
  String missingData(String list) {
    return 'కొలవలేదు: $list';
  }

  @override
  String get contactOfficer => 'దీని గురించి మీ విస్తరణ అధికారితో మాట్లాడండి.';

  @override
  String get sttUnavailable =>
      'ఈ ఫోన్‌లో ఈ భాషకు వాయిస్ ఇన్‌పుట్ లేదు. ప్రశ్న టైప్ చేయండి.';

  @override
  String get micRefused =>
      'మైక్రోఫోన్ వాడటానికి AquaVerse‌కు అనుమతి లేదు. ఫోన్ సెట్టింగ్‌లలో అనుమతించండి, లేదా టైప్ చేయండి.';

  @override
  String get ttsUnavailable =>
      'ఈ భాషకు ఈ ఫోన్‌లో స్వరం లేదు. ఫోన్ text-to-speech సెట్టింగ్‌లలో ఇన్‌స్టాల్ చేయండి.';

  @override
  String cropDay(int n) {
    return '$nవ రోజు';
  }

  @override
  String stockedOn(String date) {
    return '$dateన వేశారు';
  }

  @override
  String get stockCount => 'వేసిన సంఖ్య';

  @override
  String get stockingDate => 'వేసిన తేదీ';

  @override
  String get noCrop => 'ఈ చెరువులో పంట లేదు';

  @override
  String get startCrop => 'పంట ప్రారంభించండి';

  @override
  String get feedRecorded => 'నమోదైన మేత';

  @override
  String get deathsRecorded => 'నమోదైన మరణాలు';

  @override
  String get last90days => 'ఈ ఫోన్‌లో ఉన్నవి మాత్రమే: గరిష్ఠంగా గత 90 రోజులు.';

  @override
  String get growthMissing =>
      'బరువు, మనుగడ, పట్టుబడి అంచనాకు నమూనా బరువు కావాలి; అది నమోదు కాలేదు.';

  @override
  String get alertsTitle => 'హెచ్చరికలు';

  @override
  String get noAlerts => 'తెరిచి ఉన్న హెచ్చరికలు లేవు';

  @override
  String get noAlertsBody =>
      'హెచ్చరికలు కొలతల నుండి వస్తాయి. కొలవని చెరువుకు హెచ్చరిక రాదు.';

  @override
  String get acknowledge => 'నేను చూశాను';

  @override
  String get seen => 'చూశారు';

  @override
  String heldBack(String reason) {
    return 'నిలిపివేయబడింది: $reason';
  }

  @override
  String get alertOxygen => 'తక్కువ ఆక్సిజన్';

  @override
  String get alertAmmonia => 'ఎక్కువ అమ్మోనియా';

  @override
  String get alertPh => 'pH పరిమితి దాటింది';

  @override
  String alertMeasured(String value, String limit) {
    return 'కొలత $value, పరిమితి $limit';
  }

  @override
  String get notificationsTitle => 'నోటిఫికేషన్లు';

  @override
  String get noNotifications => 'ఇంకా నోటిఫికేషన్లు లేవు';

  @override
  String get unsentTitle => 'ఇంకా పంపనివి';

  @override
  String get unsentEmpty => 'అన్నీ పంపబడ్డాయి';

  @override
  String get sendAgain => 'మళ్లీ పంపండి';

  @override
  String get discard => 'తొలగించండి';

  @override
  String get discardTitle => 'ఈ నమోదును తొలగించాలా?';

  @override
  String get discardBody => 'ఇది ఈ ఫోన్‌లోనే ఉంది. తిరిగి పొందలేరు.';

  @override
  String get kindLog => 'నీటి కొలత';

  @override
  String get kindFeeding => 'మేత నమోదు';

  @override
  String get kindMortality => 'మరణాల లెక్క';

  @override
  String get kindPond => 'కొత్త చెరువు';

  @override
  String get kindCrop => 'కొత్త పంట';

  @override
  String get kindVisit => 'క్షేత్ర సందర్శన';

  @override
  String get kindTask => 'పని';

  @override
  String get kindPhoto => 'ఫోటో';

  @override
  String get settingsTitle => 'సెట్టింగ్‌లు';

  @override
  String get language => 'భాష';

  @override
  String get appearance => 'రూపం';

  @override
  String get themeSystem => 'ఫోన్ లాగే';

  @override
  String get themeLight => 'లైట్';

  @override
  String get themeDark => 'డార్క్';

  @override
  String get pushOn => 'యాప్ మూసి ఉన్నా హెచ్చరికలు వస్తాయి.';

  @override
  String get pushChecked =>
      'యాప్ మూసి ఉన్నప్పుడు సుమారు 15 నిమిషాలకోసారి చూస్తుంది. తక్షణ హెచ్చరికలు ఈ బిల్డ్‌లో లేవు.';

  @override
  String get pushDenied => 'ఆఫ్. ఈ ఫోన్‌లో హెచ్చరికలు కనిపించవు.';

  @override
  String get allowNotifications => 'నోటిఫికేషన్లను అనుమతించండి';

  @override
  String get onDeviceAi => 'ఈ ఫోన్‌లో AI';

  @override
  String get aiDownloadable =>
      'ఆఫ్‌లైన్ సమాధానాలకు Gemini Nano డౌన్‌లోడ్ చేయవచ్చు. Wi-Fi వాడండి.';

  @override
  String get aiDownloading => 'Gemini Nano డౌన్‌లోడ్ అవుతోంది.';

  @override
  String get aiUnavailable =>
      'ఈ ఫోన్ Gemini Nanoకు మద్దతు ఇవ్వదు. ఆఫ్‌లైన్ సమాధానాలు అంతర్గత గైడ్ నుండి వస్తాయి.';

  @override
  String get download => 'డౌన్‌లోడ్';

  @override
  String get signOut => 'సైన్ అవుట్';

  @override
  String get signOutTitle => 'సైన్ అవుట్ చేయాలా?';

  @override
  String get signOutBody =>
      'పొలం డేటా ఈ ఫోన్ నుండి తీసివేయబడుతుంది. మళ్లీ సైన్ ఇన్‌కు కొత్త కోడ్ కావాలి.';

  @override
  String signOutUnsent(int n) {
    return '$n నమోదులు ఇంకా పంపలేదు. మళ్లీ సైన్ ఇన్ చేసేవరకు ఈ ఫోన్‌లోనే ఉంటాయి.';
  }

  @override
  String get helpTitle => 'చెరువు గైడ్';

  @override
  String get helpNote =>
      'ఇంటర్నెట్ లేకున్నా పనిచేస్తుంది. ఇది సాధారణ మార్గదర్శకం; మీ చెరువు మీ అధికారికి తెలుసు.';

  @override
  String get guideOxygenTitle => 'ఆక్సిజన్ తక్కువ';

  @override
  String get guideOxygen =>
      'అన్ని ఏరేటర్లను వెంటనే నడపండి. ఆక్సిజన్ కోలుకునే వరకు మేత ఆపండి. సూర్యోదయానికి ముందు ఆక్సిజన్ అతి తక్కువగా ఉంటుంది; అప్పుడు కొలతను చూడండి. ఉపరితలంపై ఊపిరాడకపోవడం, గట్టు వద్ద గుమిగూడడం అత్యవసర పరిస్థితి.';

  @override
  String get guideAmmoniaTitle => 'అమ్మోనియా ఎక్కువ';

  @override
  String get guideAmmonia =>
      'మేత తగ్గించండి; తినని మేత అమ్మోనియాగా మారుతుంది. ఏరేటర్ నడుపుతూ ఉండండి. pH, ఉష్ణోగ్రత ఎక్కువైతే అమ్మోనియా మరింత హానికరం. ఎక్కువ నీరు మార్చే ముందు అధికారిని అడగండి.';

  @override
  String get guideFeedTitle => 'ఎంత మేత';

  @override
  String get guideFeed =>
      'చెక్ ట్రే చూసి నిర్ణయించండి. ట్రే ఖాళీగా ఉంటే కొద్దిగా పెంచవచ్చు; మిగిలితే తగ్గించండి. ఆక్సిజన్ తక్కువగా ఉన్నప్పుడు, భారీ వర్షంలో మేత వేయకండి. కచ్చితమైన పరిమాణానికి నమూనా బరువు కావాలి.';

  @override
  String get guideDeathsTitle => 'జీవులు చనిపోతున్నాయి';

  @override
  String get guideDeaths =>
      'ముందుగా ఆక్సిజన్ కొలతను చూడండి. చనిపోయిన వాటిని లెక్కించి, తొలగించండి. నీరు, వలలు, జీవులను మరో చెరువుకు మార్చకండి. ల్యాబ్ పరీక్షకు కొన్నింటిని మంచులో ఉంచి, అదే రోజు అధికారికి కాల్ చేయండి.';

  @override
  String get guideWaterTitle => 'pH, ఉప్పదనం, వర్షం';

  @override
  String get guideWater =>
      'pHను తెల్లవారుజామున, మళ్లీ మధ్యాహ్నం చూడండి; పెద్ద మార్పు జీవులకు ఒత్తిడి. భారీ వర్షం ఉప్పదనం, pH, ఉష్ణోగ్రతను త్వరగా తగ్గిస్తుంది; వర్షం తర్వాత కొలతలు చూసి ఏరేటర్లు నడపండి.';

  @override
  String get guideHarvestTitle => 'ఎప్పుడు పట్టుబడి';

  @override
  String get guideHarvest =>
      'నమూనా బరువు, ఆ పరిమాణానికి కొనుగోలుదారు ధర, జీవుల ఆరోగ్యం చూసి నిర్ణయించండి. ఈ యాప్‌లో మార్కెట్ ధరలు లేవు. నమూనా తీయడానికి అధికారి సహాయం అడగండి.';

  @override
  String get guideTreatmentTitle => 'మందులు, రసాయనాలు';

  @override
  String get guideTreatment =>
      'ఈ యాప్ మందులు లేదా మోతాదులు సూచించదు. తప్పు మందు పంటను చంపవచ్చు లేదా అమ్మలేనిదిగా చేయవచ్చు. విస్తరణ అధికారిని లేదా చేపల ఆరోగ్య ల్యాబ్‌ను అడగండి.';

  @override
  String localReading(String pond, String name, String value, String time) {
    return '$pond: $name $value, $time.';
  }

  @override
  String get localStale =>
      'ఈ కొలత పాతది; ఇప్పటి పరిస్థితిని చూపదు. సెన్సార్ పనిచేస్తోందో చూడండి.';

  @override
  String get overviewNeeds => 'ముందుగా చూడాల్సినవి';

  @override
  String get overviewCalm =>
      'ఉన్న కొలతల ప్రకారం ఏ చెరువూ పరిమితికి దగ్గరగా లేదు.';

  @override
  String get countFarmers => 'రైతులు';

  @override
  String get countPonds => 'చెరువులు';

  @override
  String get countVisitsToday => 'ఈ రోజు సందర్శనలు';

  @override
  String get countOverdue => 'ఆలస్యమైన సందర్శనలు';

  @override
  String get countTasks => 'పెండింగ్ పనులు';

  @override
  String get searchFarms => 'రైతు, చెరువు లేదా గ్రామం వెతకండి';

  @override
  String get noMatches => 'సరిపోయేవి లేవు.';

  @override
  String get triageNote =>
      'అత్యవసరమైనవి ముందు. ఇటీవలి కొలత లేనివి బాగున్న వాటికంటే ముందు వస్తాయి.';

  @override
  String get planVisit => 'సందర్శన ప్లాన్ చేయండి';

  @override
  String get visitWhen => 'తేదీ, సమయం';

  @override
  String get visitPurpose => 'ఉద్దేశం';

  @override
  String get visitPlanned => 'ప్లాన్ చేసింది';

  @override
  String get visitOverdue => 'ఆలస్యం';

  @override
  String get visitCompleted => 'పూర్తయింది';

  @override
  String get visitCancelled => 'రద్దు';

  @override
  String get completeVisit => 'సందర్శన పూర్తి చేయండి';

  @override
  String get cancelVisit => 'సందర్శన రద్దు చేయండి';

  @override
  String get observations => 'మీరు చూసింది';

  @override
  String get recommendations => 'మీరు ఇచ్చిన సలహా';

  @override
  String get followUp => 'తదుపరి తేదీ';

  @override
  String get noVisits => 'ప్లాన్ చేసిన సందర్శనలు లేవు';

  @override
  String get noVisitsBody => 'చెరువు పేజీ నుండి ప్లాన్ చేయండి.';

  @override
  String get giveTask => 'పని ఇవ్వండి';

  @override
  String get taskKind => 'రకం';

  @override
  String get taskAeration => 'గాలి నింపడం';

  @override
  String get taskFeeding => 'మేత';

  @override
  String get taskWater => 'నీటి మార్పిడి';

  @override
  String get taskSampling => 'నమూనా సేకరణ';

  @override
  String get taskOther => 'ఇతర';

  @override
  String get instructions => 'రైతు చేయాల్సింది';

  @override
  String dueBy(String date) {
    return '$date లోపు';
  }

  @override
  String get taskOpen => 'పెండింగ్';

  @override
  String get taskDone => 'పూర్తయింది';

  @override
  String get taskDeclined => 'చేయలేకపోయారు';

  @override
  String get tasksForPond => 'ఈ చెరువుకు పనులు';

  @override
  String version(String version) {
    return 'వెర్షన్ $version';
  }

  @override
  String get aiAvailable =>
      'Gemini Nano సిద్ధం. ఆఫ్‌లైన్ సమాధానాలను ఇంగ్లీషులో రాస్తుంది.';

  @override
  String get alertRight => 'ఈ హెచ్చరిక సరైనదేనా?';

  @override
  String get thanks => 'నమోదు చేశాం. హెచ్చరికలు మెరుగవడానికి సహాయపడుతుంది.';

  @override
  String get finishCrop => 'పంట పట్టుబడి అయింది';

  @override
  String get finishCropTitle => 'ఈ పంటను ముగించాలా?';

  @override
  String get finishCropBody =>
      'దీని రికార్డులు ఉంటాయి. తర్వాత ఈ చెరువులో కొత్త పంట ప్రారంభించవచ్చు.';

  @override
  String get clear => 'తొలగించండి';

  @override
  String openAlerts(int n) {
    return 'తెరిచి ఉన్న హెచ్చరికలు: $n';
  }

  @override
  String legacyCount(int n) {
    return 'మునుపటి వెర్షన్ నుండి $n, పంపలేదు';
  }

  @override
  String legacyLeft(int n) {
    return 'ఈ యాప్ మునుపటి వెర్షన్‌లో పంపని నమోదులు: $n. అవి ఈ ఖాతాలో లేని చెరువులవి. అవి ఇంకా ఈ ఫోన్‌లో ఉన్నాయి.';
  }

  @override
  String get widgetName => 'నా చెరువు';

  @override
  String get widgetDescription => 'మీ చెరువు ఆక్సిజన్ మరియు పరిస్థితి';

  @override
  String get widgetEmpty => 'మీ చెరువును ఇక్కడ చూడటానికి AquaVerse తెరవండి.';

  @override
  String get widgetAdd => 'నా చెరువును హోమ్ స్క్రీన్‌పై చూపించు';

  @override
  String get widgetAddBody => 'యాప్ తెరవకుండానే ఆక్సిజన్, పరిస్థితి';

  @override
  String get batteryTitle => 'హెచ్చరికలు ఆలస్యంగా రావచ్చు';

  @override
  String get batteryBody =>
      'బ్యాటరీ సేవర్ వాటిని ఆపవచ్చు. ఇక్కడ నొక్కి, బ్యాటరీలో బ్యాక్‌గ్రౌండ్ యాక్టివిటీని అనుమతించండి.';

  @override
  String widgetOxygenLow(String limit) {
    return '$limit mg/L కంటే తక్కువ. ఏరేటర్లు నడపండి; మేత వేయకండి.';
  }

  @override
  String get widgetTemperature => 'నీరు';
}
