// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagline => 'Better decisions, better harvest';

  @override
  String get getStarted => 'Get started';

  @override
  String get continueBtn => 'Continue';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get retry => 'Try again';

  @override
  String optional(String label) {
    return '$label (optional)';
  }

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get navToday => 'Today';

  @override
  String get navPonds => 'Pond';

  @override
  String get navPhoto => 'Photo';

  @override
  String get navAsk => 'Aqua AI';

  @override
  String get navCrop => 'Crop';

  @override
  String get navOverview => 'Overview';

  @override
  String get navFarms => 'Farms';

  @override
  String get navTriage => 'Triage';

  @override
  String get navVisits => 'Visits';

  @override
  String get navAssistant => 'Aqua AI';

  @override
  String get welcomeTitle => 'Know your pond before it tells you the hard way';

  @override
  String get welcomeBody =>
      'Readings, alerts and advice for shrimp and fish ponds. Works without a connection.';

  @override
  String get languageTitle => 'Choose your language';

  @override
  String get languageNote => 'You can change this later in Settings.';

  @override
  String get introTitle => 'What this app does';

  @override
  String get intro1 =>
      'The pond\'s sensors send the readings. You only take a photo of the water; it is kept on this phone and sent when there is a connection.';

  @override
  String get intro2 =>
      'See which pond needs you first. When there is no recent reading, the app says so.';

  @override
  String get intro3 =>
      'Ask questions by voice in your language. Answers use your pond\'s own records.';

  @override
  String get listen => 'Listen';

  @override
  String get stopListening => 'Stop';

  @override
  String get roleTitle => 'Who are you?';

  @override
  String get roleFarmer => 'Farmer';

  @override
  String get roleFarmerHint => 'I look after my own ponds';

  @override
  String get roleOfficer => 'Extension officer';

  @override
  String get roleOfficerHint => 'I visit and advise farmers';

  @override
  String get officerNote =>
      'Officer accounts are set up by your department. Sign in with the number they registered.';

  @override
  String get phoneTitle => 'Sign in with your mobile number';

  @override
  String get phoneLabel => 'Mobile number';

  @override
  String get phoneNote => 'We send a 6-digit code by SMS.';

  @override
  String get phoneInvalid =>
      'Enter a 10-digit mobile number that starts with 6, 7, 8 or 9.';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String codeSentTo(String phone) {
    return 'Sent to $phone';
  }

  @override
  String get codeWrong => 'That code is not correct or has expired.';

  @override
  String get verify => 'Sign in';

  @override
  String get resend => 'Send a new code';

  @override
  String resendIn(int n) {
    return 'New code in $n s';
  }

  @override
  String get changeNumber => 'Change number';

  @override
  String demoCode(String code) {
    return 'Demo server, no SMS sent. Code: $code';
  }

  @override
  String get sessionExpired =>
      'You were signed out. Sign in again; entries saved on this phone are still here.';

  @override
  String get failOffline => 'No connection. Check mobile data or Wi-Fi.';

  @override
  String get failServer =>
      'The server did not answer properly. Try again in a few minutes.';

  @override
  String get failBusy => 'Too many tries. Wait a little, then try again.';

  @override
  String get failForbidden => 'This account is not allowed to do that.';

  @override
  String get failConflict => 'Someone else changed this first.';

  @override
  String get failInvalid => 'The server did not accept these details.';

  @override
  String get failNotFound => 'This no longer exists.';

  @override
  String get profileTitle => 'About you';

  @override
  String get profileWhy =>
      'Your officer sees your name and village. District alerts depend on your district.';

  @override
  String get name => 'Name';

  @override
  String get village => 'Village';

  @override
  String get district => 'District';

  @override
  String get required => 'Fill this in.';

  @override
  String get restrictedTitle => 'This account cannot use the app';

  @override
  String get restrictedBody =>
      'The app is for farmers and extension officers. Ask your department to check the role on your account.';

  @override
  String get statusGood => 'Good';

  @override
  String get statusWatch => 'Watch';

  @override
  String get statusCritical => 'Act now';

  @override
  String get statusUnknown => 'Not known';

  @override
  String get statusGoodLine => 'Recent readings are within the limits.';

  @override
  String get statusWatchLine =>
      'Something is near or past a limit. Check again soon.';

  @override
  String get statusCriticalLine =>
      'Something is past a safe limit. Go to the pond now.';

  @override
  String get statusUnknownLine =>
      'There is no recent sensor reading, so its condition is not known.';

  @override
  String get oxygen => 'Oxygen';

  @override
  String get ph => 'pH';

  @override
  String get temperature => 'Water temperature';

  @override
  String get salinity => 'Salinity';

  @override
  String get ammonia => 'Ammonia';

  @override
  String get turbidity => 'Turbidity';

  @override
  String limitLabel(String value) {
    return 'Limit $value';
  }

  @override
  String oxygenBelowLimit(String limit, String species) {
    return 'Below the $limit mg/L limit for $species. Run the aerators and do not feed.';
  }

  @override
  String get justNow => 'just now';

  @override
  String minutesAgo(int n) {
    return '$n min ago';
  }

  @override
  String hoursAgo(int n) {
    return '$n h ago';
  }

  @override
  String daysAgo(int n) {
    return '$n days ago';
  }

  @override
  String get sourceManual => 'entered by hand';

  @override
  String get sourceSensor => 'sensor';

  @override
  String get sourceImport => 'imported';

  @override
  String get sourceSimulated => 'simulated';

  @override
  String get simulatedBanner => 'Demo data, not measurements from a real pond';

  @override
  String offlineSince(String time) {
    return 'Offline. Last updated $time.';
  }

  @override
  String get offlineNever => 'Offline. Nothing has been downloaded yet.';

  @override
  String updatedAt(String time) {
    return 'Updated $time';
  }

  @override
  String get updating => 'Updating…';

  @override
  String get updateFailed => 'Could not update. It will try again.';

  @override
  String waitingCount(int n) {
    return '$n waiting to send';
  }

  @override
  String refusedCount(int n) {
    return '$n not accepted';
  }

  @override
  String get waiting => 'Waiting to send';

  @override
  String get refused => 'Not accepted';

  @override
  String greeting(String name) {
    return 'Vanakkam, $name';
  }

  @override
  String get otherPonds => 'Other ponds';

  @override
  String get tasksTitle => 'From your officer';

  @override
  String get markDone => 'Mark as done';

  @override
  String get cannotDo => 'Cannot do this';

  @override
  String get adviceTitle => 'Advice for your district';

  @override
  String get noPonds => 'No pond yet';

  @override
  String get noPondsBody => 'Add your pond to see its sensor readings.';

  @override
  String get noPondsOfficer =>
      'No ponds are assigned to you. Ask your department to set your district.';

  @override
  String get addPond => 'Add pond';

  @override
  String get pondName => 'Pond name';

  @override
  String get species => 'Species';

  @override
  String get speciesVannamei => 'Vannamei shrimp';

  @override
  String get speciesTilapia => 'GIFT tilapia';

  @override
  String get speciesMagur => 'Magur catfish';

  @override
  String get areaHectares => 'Area in hectares';

  @override
  String get depthMeters => 'Depth in metres';

  @override
  String get checkPond => 'Photograph the water';

  @override
  String get readings => 'Latest readings';

  @override
  String get notMeasured => 'Not measured';

  @override
  String get oxygenChart => 'Oxygen over the last 3 days';

  @override
  String get chartEmpty => 'No oxygen readings in the last 3 days.';

  @override
  String get forecastTitle => 'Lowest oxygen expected in the next 24 hours';

  @override
  String forecastRange(String low, String high, String time) {
    return '$low to $high mg/L, around $time';
  }

  @override
  String get forecastNote =>
      'An estimate from this pond\'s own past readings. It does not replace measuring.';

  @override
  String get forecastBelow =>
      'Oxygen is already lower than is usual for this pond, so its past readings cannot say how low it will go. Keep measuring.';

  @override
  String get forecastNone =>
      'No forecast. It needs more oxygen readings, or a connection.';

  @override
  String get riskTitle => 'Disease stress risk';

  @override
  String get riskLow => 'Low';

  @override
  String get riskMedium => 'Medium';

  @override
  String get riskHigh => 'High';

  @override
  String get riskNone => 'Cannot be estimated without recent readings.';

  @override
  String get riskNote =>
      'Worked out by the risk model on the server from the pond\'s readings.';

  @override
  String get feed7d => 'Feed, last 7 days';

  @override
  String get deaths7d => 'Deaths, last 7 days';

  @override
  String get notRecorded => 'Not recorded';

  @override
  String get history => 'Records';

  @override
  String get historyEmpty => 'Nothing recorded yet.';

  @override
  String get callFarmer => 'Call farmer';

  @override
  String get callFailed => 'This phone cannot place the call.';

  @override
  String get photoTitle => 'Water photo';

  @override
  String get choosePond => 'Which pond is it?';

  @override
  String get pond => 'Pond';

  @override
  String get sectionFeed => 'Feed';

  @override
  String get sectionDeaths => 'Deaths';

  @override
  String get tray => 'Check tray';

  @override
  String get trayEmpty => 'Empty';

  @override
  String get trayPartial => 'Some left';

  @override
  String get trayFull => 'Not eaten';

  @override
  String get notes => 'Notes';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get takeAgain => 'Take again';

  @override
  String get sendPhoto => 'Send photo';

  @override
  String get photoNote =>
      'The photo is kept next to the sensor readings of that moment, for you and your officer. The app does not judge the water from the photo.';

  @override
  String get photosTitle => 'Water photos';

  @override
  String get photosEmpty => 'No photos yet.';

  @override
  String get photosFailed =>
      'Sent photos could not be loaded. They need a connection.';

  @override
  String get photoNoReadings => 'No sensor reading from that time.';

  @override
  String get photoFailed => 'The photo could not be opened.';

  @override
  String get savedOnPhone =>
      'Saved on this phone. It is sent when there is a connection.';

  @override
  String outOfRange(String min, String max) {
    return 'Must be between $min and $max.';
  }

  @override
  String get numberInvalid => 'Enter a number.';

  @override
  String get askTitle => 'Aqua AI';

  @override
  String get askHint => 'Type a question';

  @override
  String get askSend => 'Ask';

  @override
  String get askTapToSpeak => 'Tap and speak';

  @override
  String get listening => 'Listening…';

  @override
  String get thinking => 'Checking the records…';

  @override
  String get askOxygen => 'Is the oxygen safe tonight?';

  @override
  String get askFeed => 'How much should I feed today?';

  @override
  String get askDeaths => 'Animals are dying. What should I do?';

  @override
  String get askAmmonia => 'Is the ammonia too high?';

  @override
  String get allPonds => 'General question';

  @override
  String get fromRecords => 'From the pond\'s records';

  @override
  String get fromPhone =>
      'Answered on this phone, from saved records and the built-in guide';

  @override
  String get fromNano => 'Worded by Gemini Nano on this phone';

  @override
  String get fromAqua =>
      'Written by Aqua AI from the pond\'s records. It can be wrong.';

  @override
  String missingData(String list) {
    return 'Not measured: $list';
  }

  @override
  String get contactOfficer => 'Speak to your extension officer about this.';

  @override
  String get sttUnavailable =>
      'Voice input is not available for this language on this phone. Type your question.';

  @override
  String get micRefused =>
      'AquaVerse may not use the microphone. Allow it in the phone\'s settings, or type.';

  @override
  String get ttsUnavailable =>
      'This phone has no voice for this language. Install one in the phone\'s text-to-speech settings.';

  @override
  String cropDay(int n) {
    return 'Day $n';
  }

  @override
  String stockedOn(String date) {
    return 'Stocked on $date';
  }

  @override
  String get stockCount => 'Number stocked';

  @override
  String get stockingDate => 'Stocking date';

  @override
  String get noCrop => 'No crop is running in this pond';

  @override
  String get startCrop => 'Start a crop';

  @override
  String get feedRecorded => 'Feed recorded';

  @override
  String get deathsRecorded => 'Deaths recorded';

  @override
  String get last90days =>
      'Counts what this phone has: up to the last 90 days.';

  @override
  String get growthMissing =>
      'Weight, survival and harvest estimates need a sampled body weight, which is not recorded.';

  @override
  String get alertsTitle => 'Alerts';

  @override
  String get noAlerts => 'No open alerts';

  @override
  String get noAlertsBody =>
      'Alerts come from readings. A pond that is not measured cannot raise one.';

  @override
  String get acknowledge => 'I have seen this';

  @override
  String get seen => 'Seen';

  @override
  String heldBack(String reason) {
    return 'Held back: $reason';
  }

  @override
  String get alertOxygen => 'Low oxygen';

  @override
  String get alertAmmonia => 'High ammonia';

  @override
  String get alertPh => 'pH out of range';

  @override
  String alertMeasured(String value, String limit) {
    return 'Measured $value, limit $limit';
  }

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get noNotifications => 'No notifications yet';

  @override
  String get unsentTitle => 'Not sent yet';

  @override
  String get unsentEmpty => 'Everything has been sent';

  @override
  String get sendAgain => 'Send again';

  @override
  String get discard => 'Discard';

  @override
  String get discardTitle => 'Discard this entry?';

  @override
  String get discardBody =>
      'It is only on this phone. It cannot be brought back.';

  @override
  String get kindLog => 'Water reading';

  @override
  String get kindFeeding => 'Feeding';

  @override
  String get kindMortality => 'Death count';

  @override
  String get kindPond => 'New pond';

  @override
  String get kindCrop => 'New crop';

  @override
  String get kindVisit => 'Field visit';

  @override
  String get kindTask => 'Task';

  @override
  String get kindPhoto => 'Photo';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'Same as phone';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get pushOn => 'Alerts reach this phone even when the app is closed.';

  @override
  String get pushChecked =>
      'Checked about every 15 minutes while the app is closed. Instant alerts are not set up in this build.';

  @override
  String get pushDenied => 'Off. Alerts will not appear on this phone.';

  @override
  String get allowNotifications => 'Allow notifications';

  @override
  String get onDeviceAi => 'AI on this phone';

  @override
  String get aiDownloadable =>
      'Gemini Nano can be downloaded for offline answers. Use Wi-Fi.';

  @override
  String get aiDownloading => 'Gemini Nano is downloading.';

  @override
  String get aiUnavailable =>
      'This phone does not support Gemini Nano. Offline answers use the built-in guide.';

  @override
  String get download => 'Download';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String get signOutBody =>
      'Farm data is removed from this phone. You need a new code to sign in.';

  @override
  String signOutUnsent(int n) {
    return '$n entries are not sent yet. They stay on this phone until you sign in again.';
  }

  @override
  String get helpTitle => 'Pond guide';

  @override
  String get helpNote =>
      'Works without a connection. General guidance; your officer knows your pond.';

  @override
  String get guideOxygenTitle => 'Oxygen is low';

  @override
  String get guideOxygen =>
      'Run every aerator at once. Stop feeding until oxygen recovers. Oxygen is lowest just before sunrise, so look at the reading then. Animals gasping at the surface or crowding the edge is an emergency.';

  @override
  String get guideAmmoniaTitle => 'Ammonia is high';

  @override
  String get guideAmmonia =>
      'Cut feed, since uneaten feed becomes ammonia. Keep aerating. Ammonia is more harmful when pH and temperature are high. Ask your officer before a large water exchange.';

  @override
  String get guideFeedTitle => 'How much to feed';

  @override
  String get guideFeed =>
      'Let the check tray decide. An empty tray means the amount can go up a little; feed left on the tray means reduce it. Do not feed when oxygen is low or during heavy rain. An exact amount needs a sampled body weight.';

  @override
  String get guideDeathsTitle => 'Animals are dying';

  @override
  String get guideDeaths =>
      'Look at the oxygen reading first. Count and remove the dead. Do not move water, nets or animals to another pond. Keep a few fresh dead ones on ice for a lab test, and call your officer the same day.';

  @override
  String get guideWaterTitle => 'pH, salinity and rain';

  @override
  String get guideWater =>
      'Look at the pH in the early morning and again in the afternoon; a big swing stresses the animals. Heavy rain lowers salinity, pH and temperature quickly, so look at the readings after rain and keep the aerators on.';

  @override
  String get guideHarvestTitle => 'When to harvest';

  @override
  String get guideHarvest =>
      'Decide from a sampled body weight, the buyer\'s price for that size and the animals\' health. This app has no market prices. Ask your officer to help with sampling.';

  @override
  String get guideTreatmentTitle => 'Medicines and chemicals';

  @override
  String get guideTreatment =>
      'The app does not advise medicines or doses. A wrong one can kill the crop or make it unsellable. Ask your extension officer or a fish health lab.';

  @override
  String localReading(String pond, String name, String value, String time) {
    return '$pond: $name $value, $time.';
  }

  @override
  String get localStale =>
      'That reading is too old to describe the pond now. Check that the sensor is working.';

  @override
  String get overviewNeeds => 'Needs attention first';

  @override
  String get overviewCalm =>
      'No pond is past or near a limit in the readings you have.';

  @override
  String get countFarmers => 'Farmers';

  @override
  String get countPonds => 'Ponds';

  @override
  String get countVisitsToday => 'Visits today';

  @override
  String get countOverdue => 'Overdue visits';

  @override
  String get countTasks => 'Open tasks';

  @override
  String get searchFarms => 'Search farmer, pond or village';

  @override
  String get noMatches => 'Nothing matches that search.';

  @override
  String get triageNote =>
      'Most urgent first. Ponds without a recent reading come before ponds known to be good.';

  @override
  String get planVisit => 'Plan visit';

  @override
  String get visitWhen => 'Date and time';

  @override
  String get visitPurpose => 'Purpose';

  @override
  String get visitPlanned => 'Planned';

  @override
  String get visitOverdue => 'Overdue';

  @override
  String get visitCompleted => 'Completed';

  @override
  String get visitCancelled => 'Cancelled';

  @override
  String get completeVisit => 'Complete visit';

  @override
  String get cancelVisit => 'Cancel visit';

  @override
  String get observations => 'What you saw';

  @override
  String get recommendations => 'What you advised';

  @override
  String get followUp => 'Follow-up date';

  @override
  String get noVisits => 'No visits planned';

  @override
  String get noVisitsBody => 'Plan one from a pond\'s page.';

  @override
  String get giveTask => 'Give a task';

  @override
  String get taskKind => 'Type';

  @override
  String get taskAeration => 'Aeration';

  @override
  String get taskFeeding => 'Feeding';

  @override
  String get taskWater => 'Water exchange';

  @override
  String get taskSampling => 'Sampling';

  @override
  String get taskOther => 'Other';

  @override
  String get instructions => 'What the farmer should do';

  @override
  String dueBy(String date) {
    return 'Due by $date';
  }

  @override
  String get taskOpen => 'Open';

  @override
  String get taskDone => 'Done';

  @override
  String get taskDeclined => 'Could not be done';

  @override
  String get tasksForPond => 'Tasks for this pond';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get aiAvailable =>
      'Gemini Nano is ready. It words offline answers in English.';

  @override
  String get alertRight => 'Was this alert right?';

  @override
  String get thanks => 'Noted. It helps improve the alerts.';

  @override
  String get finishCrop => 'Crop is harvested';

  @override
  String get finishCropTitle => 'End this crop?';

  @override
  String get finishCropBody =>
      'Its records are kept. You can start a new crop in this pond afterwards.';

  @override
  String get clear => 'Clear';

  @override
  String openAlerts(int n) {
    return 'Open alerts: $n';
  }

  @override
  String legacyCount(int n) {
    return '$n from the earlier version, not sent';
  }

  @override
  String legacyLeft(int n) {
    return 'Entries from the earlier version of this app that were not sent: $n. They are for ponds that are not in this account. They are still on this phone.';
  }

  @override
  String get widgetName => 'My pond';

  @override
  String get widgetDescription => 'Oxygen and condition of your pond';

  @override
  String get widgetEmpty => 'Open AquaVerse to see your pond here.';

  @override
  String get widgetAdd => 'Show my pond on the home screen';

  @override
  String get widgetAddBody => 'Oxygen and condition, without opening the app';

  @override
  String get batteryTitle => 'Alerts may come late';

  @override
  String get batteryBody =>
      'The battery saver can hold them back. Tap here, open Battery, and allow background activity.';

  @override
  String widgetOxygenLow(String limit) {
    return 'Below $limit mg/L. Run the aerators; do not feed.';
  }

  @override
  String get widgetTemperature => 'Water';
}
