import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/onboarding_flag_store.dart';

/// Language state provider linked with Riverpod and persistent store
final appLanguageProvider = StateNotifierProvider<AppLanguageNotifier, String>((
  ref,
) {
  return AppLanguageNotifier();
});

class AppLanguageNotifier extends StateNotifier<String> {
  bool _changed = false;
  AppLanguageNotifier() : super('ta') {
    _loadStoredLanguage();
  }

  Future<void> _loadStoredLanguage() async {
    try {
      final store = await OnboardingFlagStore.create();
      if (mounted && !_changed) state = store.selectedLanguage;
    } catch (_) {}
  }

  Future<void> setLanguage(String code) async {
    if (!OnboardingFlagStore.supportedLanguages.contains(code)) return;
    _changed = true;
    state = code;
    try {
      final store = await OnboardingFlagStore.create();
      await store.setSelectedLanguage(code);
    } catch (_) {}
  }
}

/// Centralized Translation Dictionary (English & Tamil) for Bhashini & App UI
class AppTranslations {
  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      // General Navigation
      'today': 'Today',
      'log': 'Pond Check',
      'ask': 'Ask Aqua AI',
      'alerts': 'Alerts',
      'crop': 'Crop',
      'profile': 'Profile',
      'settings': 'Settings',
      'signOut': 'Sign Out',
      'language': 'Language',

      // Farmer Dashboard
      'vanakkam': 'Vanakkam,',
      'overallPondRisk': 'Overall Pond Risk',
      'lowRisk': 'Low Risk',
      'mediumRisk': 'Medium Risk',
      'highRisk': 'High Risk',
      'lowRiskDesc': 'Pond environment is stable and optimal for crop growth.',
      'mediumRiskDesc':
          'Parameters show slight variance. Monitor closely today.',
      'highRiskDesc':
          'Attention required! Environmental conditions warrant immediate check.',
      'latestParameters': 'Latest Parameters',
      'fieldCheck': 'Field Check →',
      'recentEvents': 'Recent Pond Events',
      'todayFarmAction': "Today's Farm Action",
      'pondHealthIndex': 'Pond Health Index',
      'doForecastChart': 'DO Forecast Chart',
      'feedRecommendation': 'Feed Recommendation',
      'sensorReadings': 'Live IoT Sensor Telemetry',
      'waterQualityGood': 'Water Quality Optimal',
      'advisories': 'Farm Advisories',
      'todaysAdvisories': "Today's Advisories",
      'offlineNotice': 'Ask Aqua needs internet. Connect to get answers.',
      'checkYourPond': 'Check your pond',
      'alertsSystemClear': 'Alert System Clear',
      'unackedAlerts': 'Unacknowledged Alerts',
      'reviewAlerts': 'Tap to review urgent alerts and action steps',
      'allParamsNormal': 'All parameters normal',
      'forecastDo': '24-Hour DO Forecast',
      'forecastPending': 'Forecast band live and updating',
      'tapToAskVoice': 'Tap to ask with voice',

      // Log & Media
      'pondTelemetryAndAi': 'Pond Telemetry & AI Check',
      'waterPhotosMedia': 'Water Appearance & Quality Photo Media',
      'submitWaterPhotos': 'Submit Water Photo Media',
      'dissolvedOxygen': 'Dissolved Oxygen',
      'pHLevel': 'pH Level',
      'temperature': 'Water Temperature',
      'salinity': 'Salinity',
      'ammonia': 'Ammonia Level',
      'takePondPhoto': 'Take Pond Photo',
      'selectFromGallery': 'Or select from gallery',
      'savePondCheck': 'Save Pond Check',
      'photoCheckSpeedBanner':
          'Photo Pond Check • Instant AI Analysis • Works 100% Offline',
      'capturedPhotos': 'Captured Photos',
      'aiVisionInspection': 'AI Water Vision Inspection',
      'bloomOptimal': 'Phytoplankton Bloom: Optimal Diatom',
      'bloomOptimalDesc':
          'Water surface is clear. No toxic cyanobacteria or chemical film detected.',

      // Ask AI
      'aquaAiAssistant': 'AQUA AI ASSISTANT',
      'askTitle': 'Ask Aqua',
      'tapToAsk': 'Tap Aurora AI and ask your question',
      'listeningText': 'Listening… Speak your question',
      'thinkingText': 'Aqua AI is processing…',
      'responsePrompt': 'Tap Aurora AI for new question',
      'typeQuestion': 'Type your question…',
      'recentQuestions': 'Recent Questions',
      'aquaAnswer': "Aqua's Answer",
      'callOfficer': 'Call Officer',
      'sampleQuery1': 'How much feed should I give today?',
      'sampleQuery2': 'What to do if DO drops below 4 mg/L?',
      'sampleQuery3': 'How to maintain pH balance in rainy season?',
      'sampleQuery4': 'What is the optimal ammonia level?',

      // Extension Officer
      'officerPortal': 'Extension Officer Portal',
      'sendAdvice': 'Send Advice',
      'addVisit': 'Add Visit',
      'viewReports': 'View Reports',
      'callFarmer': 'Call Farmer',
      'farmerInfo': 'Farmer Information',
      'clusterAnalytics': 'Cluster Analytics & Reports',
      'downloadPdfReport': 'Download Full District Report (PDF)',

      // Speaker & TTS
      'speakingText': 'Reading aloud in English…',
    },
    'ta': {
      // General Navigation
      'today': 'இன்று',
      'log': 'பதிவு',
      'ask': 'அக்வா AI',
      'alerts': 'எச்சரிக்கை',
      'crop': 'பயிர்',
      'profile': 'சுயவிவரம்',
      'settings': 'அமைப்புகள்',
      'signOut': 'வெளியேறு',
      'language': 'மொழி',

      // Farmer Dashboard
      'vanakkam': 'வணக்கம்,',
      'overallPondRisk': 'ஒட்டுமொத்தக் குளத்து அபாய நிலை',
      'lowRisk': 'குறைந்த அபாயம்',
      'mediumRisk': 'நடுத்தர அபாயம்',
      'highRisk': 'அதிக அபாயம்',
      'lowRiskDesc':
          'குளத்தின் சூழ்நிலை பாதுகாப்பாகவும் வளர்ப்பிற்கு உகந்ததாகவும் உள்ளது.',
      'mediumRiskDesc':
          'அளவீடுகளில் சிறிய மாற்றம் உள்ளது. இன்று உன்னிப்பாகக் கவனிக்கவும்.',
      'highRiskDesc':
          'கவனத்திற்கு! சுற்றுப்புற சூழ்நிலை காரணமாக உடனடி குளத்து சோதனை தேவை.',
      'latestParameters': 'சமீபத்திய நீர் அளவீடுகள்',
      'fieldCheck': 'நேரடிச் சோதனை →',
      'recentEvents': 'சமீபத்திய நிகழ்வுகள்',
      'todayFarmAction': 'இன்றைய பண்ணை நடவடிக்கை',
      'pondHealthIndex': 'குளத்தின் ஆரோக்கிய நிலை',
      'doForecastChart': 'ஆக்சிஜன் கணிப்பு வரைபடம்',
      'feedRecommendation': 'தீவனப் பரிந்துரை',
      'sensorReadings': 'நேரலை சென்சார் அளவீடுகள்',
      'waterQualityGood': 'நீரின் தரம் சிறப்பாக உள்ளது',
      'advisories': 'பண்ணை ஆலோசனைகள்',
      'todaysAdvisories': 'இன்றைய பண்ணை ஆலோசனைகள்',
      'offlineNotice': 'பதில்களைப் பெற இணைய இணைப்பு தேவை.',
      'checkYourPond': 'குளத்தைச் சோதிக்கவும்',
      'alertsSystemClear': 'அனைத்து எச்சரிக்கைகளும் சீராக உள்ளன',
      'unackedAlerts': 'கவனிக்கப்படாத எச்சரிக்கைகள்',
      'reviewAlerts': 'அவசர எச்சரிக்கைகளை மதிப்பாய்வு செய்யவும்',
      'allParamsNormal': 'அனைத்து அளவீடுகளும் சீராக உள்ளன',
      'forecastDo': '24 மணி நேர ஆக்சிஜன் கணிப்பு',
      'forecastPending': 'கணிப்பு விவரங்கள் நேரலையில் பெறப்படுகின்றன',
      'tapToAskVoice': 'குரல் மூலம் கேட்கத் தொடவும்',

      // Log & Media
      'pondTelemetryAndAi': 'குளத்து சென்சார் & AI பரிசோதனை',
      'waterPhotosMedia': 'நீர் தோற்றம் & தரம் புகைப்படங்கள்',
      'submitWaterPhotos': 'நீரின் புகைப்படங்களைச் சமர்ப்பி',
      'dissolvedOxygen': 'கரைந்த ஆக்சிஜன் (DO)',
      'pHLevel': 'pH நிலை (pH)',
      'temperature': 'வெப்பநிலை (Temp)',
      'salinity': 'உவர்ப்புத் தன்மை (Salinity)',
      'ammonia': 'அமோனியா அளவு (Ammonia)',
      'takePondPhoto': 'குளத்துப் படம் எடுக்கவும்',
      'selectFromGallery': 'அல்லது கேலரியில் இருந்து தேர்வு செய்யவும்',
      'savePondCheck': 'குளத்துப் பரிசோதனையைச் சேமி',
      'photoCheckSpeedBanner':
          'புகைப்படப் பரிசோதனை • உடனடி AI பகுப்பாய்வு • ஆஃப்லைனில் செயல்படும்',
      'capturedPhotos': 'தேர்ந்தெடுக்கப்பட்ட படங்கள்',
      'aiVisionInspection': 'AI நீர் தர பரிசோதனை',
      'bloomOptimal': 'பாசி அடர்த்தி: உகந்தது (Diatom)',
      'bloomOptimalDesc':
          'நீரின் மேற்பரப்பு சீராக உள்ளது. நச்சுப் பாசி அல்லது எண்ணெய் படலம் இல்லை.',

      // Ask AI
      'aquaAiAssistant': 'அக்வா AI உதவியாளர்',
      'askTitle': 'அக்வாவிடம் கேளுங்கள்',
      'tapToAsk': 'ஆரோரா AI-ஐ தொட்டு உங்கள் கேள்வியைக் கேளுங்கள்',
      'listeningText': 'கேட்கிறது… உங்கள் கேள்வியைப் பேசுங்கள்',
      'thinkingText': 'அக்வா AI செயலாக்குகிறது…',
      'responsePrompt': 'புதிய கேள்விக்கு ஆரோரா AI-ஐ தொடவும்',
      'typeQuestion': 'உங்கள் கேள்வியைத் தட்டச்சு செய்க…',
      'recentQuestions': 'சமீபத்திய கேள்விகள்',
      'aquaAnswer': 'அக்வாவின் பதில்',
      'callOfficer': 'அலுவலரை அழைக்கவும்',
      'sampleQuery1': 'இன்று மீன்களுக்கு எவ்வளவு தீவனம் போட வேண்டும்?',
      'sampleQuery2': 'ஆக்சிஜன் 4 mg/L கீழே குறைந்தால் என்ன செய்ய வேண்டும்?',
      'sampleQuery3': 'மழைக்காலத்தில் pH சமநிலை பராமரிப்பது எப்படி?',
      'sampleQuery4': 'அமோனியா அளவை எவ்வாறு கட்டுப்படுத்துவது?',

      // Extension Officer
      'officerPortal': 'விரிவாக்க அலுவலர் தளம்',
      'sendAdvice': 'ஆலோசனை அனுப்பு',
      'addVisit': 'பார்வை பதிவு',
      'viewReports': 'அறிக்கைகளைப் பார்',
      'callFarmer': 'விவசாயியை அழைக்கவும்',
      'farmerInfo': 'விவசாயியின் விவரங்கள்',
      'clusterAnalytics': 'மாவட்டக் குழு பகுப்பாய்வு',
      'downloadPdfReport': 'முழு அறிக்கையைப் பதிவிறக்கு (PDF)',

      // Speaker & TTS
      'speakingText': 'தமிழில் குரல் வழிகாட்டல் இயங்குகிறது…',
    },
  };

  static String getText(String key, String langCode) {
    final langMap = _localizedValues[langCode] ?? _localizedValues['ta']!;
    return langMap[key] ?? _localizedValues['en']?[key] ?? key;
  }
}
