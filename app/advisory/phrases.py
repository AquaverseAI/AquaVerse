"""Assistant wording in English, Tamil, Telugu and Hindi.

Telugu and Hindi, and the Tamil field terms, still need review by a native
speaker who works in aquaculture before a public release.
"""

from __future__ import annotations

LANGUAGES = ("en", "ta", "te", "hi")

UNITS = {
    "dissolved_oxygen_mgl": "mg/L",
    "ph": "",
    "temperature_c": "°C",
    "ammonia_nh3_mgl": "mg/L",
    "salinity_ppt": "ppt",
}

PARAMETERS: dict[str, dict[str, str]] = {
    "dissolved_oxygen_mgl": {
        "en": "Oxygen", "ta": "ஆக்சிஜன்", "te": "ఆక్సిజన్", "hi": "ऑक्सीजन",
    },
    "ph": {"en": "pH", "ta": "pH", "te": "pH", "hi": "pH"},
    "temperature_c": {
        "en": "Water temperature", "ta": "நீர் வெப்பநிலை", "te": "నీటి ఉష్ణోగ్రత", "hi": "पानी का तापमान",
    },
    "ammonia_nh3_mgl": {"en": "Ammonia", "ta": "அம்மோனியா", "te": "అమ్మోనియా", "hi": "अमोनिया"},
    "salinity_ppt": {"en": "Salinity", "ta": "உப்புத்தன்மை", "te": "ఉప్పదనం", "hi": "खारापन"},
}  # fmt: skip

SOURCES: dict[str, dict[str, str]] = {
    "manual": {
        "en": "entered by hand", "ta": "கையால் பதிவு", "te": "చేతితో నమోదు", "hi": "हाथ से दर्ज",
    },
    "sensor": {"en": "sensor", "ta": "சென்சார்", "te": "సెన్సార్", "hi": "सेंसर"},
    "import": {"en": "imported", "ta": "இறக்குமதி", "te": "దిగుమతి", "hi": "आयातित"},
    "simulated": {"en": "simulated", "ta": "மாதிரி தரவு", "te": "నమూనా డేటా", "hi": "नमूना डेटा"},
}  # fmt: skip

_PHRASES: dict[str, dict[str, str]] = {
    "simulated": {
        "en": "This answer uses simulated demo data, not measurements from a real pond.",
        "ta": "இந்தப் பதில் மாதிரி தரவை அடிப்படையாகக் கொண்டது; உண்மையான குளத்தின் அளவீடு அல்ல.",
        "te": "ఈ సమాధానం నమూనా డేటా ఆధారంగా ఉంది; నిజమైన చెరువు కొలతలు కావు.",
        "hi": "यह उत्तर नमूना डेटा पर आधारित है, असली तालाब की माप पर नहीं।",
    },
    "no_readings": {
        "en": "{pond} has no recent readings, so I cannot tell you its condition. "
        "Check that its sensors are working.",
        "ta": "{pond} குளத்தில் சமீபத்திய அளவீடுகள் இல்லை; அதன் நிலையைச் சொல்ல முடியாது. "
        "சென்சார்கள் இயங்குகின்றனவா என்று பாருங்கள்.",
        "te": "{pond} కు ఇటీవలి కొలతలు లేవు, కాబట్టి దాని పరిస్థితి చెప్పలేను. "
        "దాని సెన్సార్లు పనిచేస్తున్నాయో చూడండి.",
        "hi": "{pond} की हाल की कोई माप नहीं है, इसलिए उसकी स्थिति नहीं बता सकता। "
        "देखें कि उसके सेंसर चल रहे हैं।",
    },
    "stale": {
        "en": "The last reading is {hours} hours old, so I cannot tell you the condition now. "
        "Check the sensor before you decide.",
        "ta": "கடைசி அளவீடு {hours} மணி நேரம் பழையது; இப்போதைய நிலையைச் சொல்ல முடியாது. "
        "முடிவெடுக்கும் முன் சென்சாரைச் சரிபாருங்கள்.",
        "te": "చివరి కొలత {hours} గంటల క్రితంది, కాబట్టి ఇప్పటి పరిస్థితి చెప్పలేను. "
        "నిర్ణయించే ముందు సెన్సార్‌ను చూడండి.",
        "hi": "आखिरी माप {hours} घंटे पुरानी है, इसलिए अभी की स्थिति नहीं बता सकता। "
        "फैसला लेने से पहले सेंसर देखें।",
    },
    "reading": {
        "en": "{name}: {value} {unit} ({when}, {source}).",
        "ta": "{name}: {value} {unit} ({when}, {source}).",
        "te": "{name}: {value} {unit} ({when}, {source}).",
        "hi": "{name}: {value} {unit} ({when}, {source}).",
    },
    "ago_minutes": {
        "en": "{n} min ago", "ta": "{n} நிமிடம் முன்", "te": "{n} నిమిషాల క్రితం", "hi": "{n} मिनट पहले",
    },
    "ago_hours": {
        "en": "{n} h ago", "ta": "{n} மணி முன்", "te": "{n} గంటల క్రితం", "hi": "{n} घंटे पहले",
    },
    "ago_days": {
        "en": "{n} days ago", "ta": "{n} நாள் முன்", "te": "{n} రోజుల క్రితం", "hi": "{n} दिन पहले",
    },
    "oxygen_lethal": {
        "en": "This is dangerously low. Run every aerator now and do not feed.",
        "ta": "இது மிகவும் ஆபத்தான குறைந்த அளவு. எல்லா ஏரேட்டர்களையும் உடனே இயக்குங்கள்; தீவனம் போடாதீர்கள்.",
        "te": "ఇది ప్రమాదకరంగా తక్కువ. అన్ని ఏరేటర్లను వెంటనే నడపండి; మేత వేయకండి.",
        "hi": "यह खतरनाक रूप से कम है। सभी एरेटर तुरंत चलाएँ और चारा न दें।",
    },
    "oxygen_low": {
        "en": "This is below the {limit} mg/L stress limit. Run the aerators and check again in "
        "an hour.",
        "ta": "இது {limit} mg/L பாதுகாப்பு வரம்பை விடக் குறைவு. ஏரேட்டரை இயக்கி, ஒரு மணி நேரத்தில் "
        "அளவீட்டை மீண்டும் பாருங்கள்.",
        "te": "ఇది {limit} mg/L ఒత్తిడి పరిమితి కంటే తక్కువ. ఏరేటర్లు నడిపి, గంటలో కొలతను మళ్లీ చూడండి.",
        "hi": "यह {limit} mg/L की तनाव सीमा से कम है। एरेटर चलाएँ और एक घंटे में माप फिर देखें।",
    },
    "oxygen_ok": {
        "en": "This is above the {limit} mg/L stress limit.",
        "ta": "இது {limit} mg/L பாதுகாப்பு வரம்புக்கு மேல் உள்ளது.",
        "te": "ఇది {limit} mg/L ఒత్తిడి పరిమితి కంటే ఎక్కువ.",
        "hi": "यह {limit} mg/L की तनाव सीमा से ऊपर है।",
    },
    "oxygen_night": {
        "en": "Over the next 12 hours the lowest oxygen is usually {low} to {high} mg/L, going by "
        "this pond's own past readings.",
        "ta": "இந்தக் குளத்தின் முந்தைய அளவீடுகளின்படி, அடுத்த 12 மணி நேரத்தில் ஆக்சிஜன் "
        "குறைந்தபட்சம் {low} முதல் {high} mg/L வரை இருக்கலாம்.",
        "te": "ఈ చెరువు గత కొలతల ప్రకారం, వచ్చే 12 గంటల్లో కనిష్ఠ ఆక్సిజన్ సాధారణంగా {low} నుండి "
        "{high} mg/L ఉంటుంది.",
        "hi": "इस तालाब की पिछली मापों के अनुसार, अगले 12 घंटों में सबसे कम ऑक्सीजन आम तौर पर {low} से "
        "{high} mg/L रहती है।",
    },
    "oxygen_night_unknown": {
        "en": "Oxygen is already lower than is usual for this pond, so its past readings cannot say "
        "how low it will go. Keep measuring.",
        "ta": "இந்தக் குளத்தில் வழக்கத்தை விட ஆக்சிஜன் ஏற்கனவே குறைவாக உள்ளது. எனவே அது எவ்வளவு "
        "குறையும் என்று முந்தைய அளவீடுகளால் கூற முடியாது. தொடர்ந்து அளவிடுங்கள்.",
        "te": "ఈ చెరువులో ఆక్సిజన్ ఇప్పటికే సాధారణం కంటే తక్కువగా ఉంది. కాబట్టి అది ఎంత తగ్గుతుందో గత "
        "కొలతలు చెప్పలేవు. కొలుస్తూ ఉండండి.",
        "hi": "इस तालाब में ऑक्सीजन पहले से ही सामान्य से कम है, इसलिए पिछली माप नहीं बता सकतीं कि यह "
        "कितनी घटेगी। मापते रहें।",
    },
    "ammonia_high": {
        "en": "This is high. Reduce feed, keep aerating, and ask your officer about water exchange.",
        "ta": "இது அதிகம். தீவனத்தைக் குறைத்து, ஏரேட்டரை இயக்குங்கள்; நீர் மாற்றம் பற்றி "
        "அதிகாரியிடம் கேளுங்கள்.",
        "te": "ఇది ఎక్కువ. మేత తగ్గించి, ఏరేటర్ నడపండి; నీటి మార్పిడి గురించి అధికారిని అడగండి.",
        "hi": "यह ज़्यादा है। चारा घटाएँ, एरेटर चलाते रहें और पानी बदलने के बारे में अधिकारी से पूछें।",
    },
    "ammonia_ok": {
        "en": "This is within the alert limit.",
        "ta": "இது எச்சரிக்கை வரம்புக்குள் உள்ளது.",
        "te": "ఇది హెచ్చరిక పరిమితిలోపే ఉంది.",
        "hi": "यह चेतावनी सीमा के भीतर है।",
    },
    "feed_hold": {
        "en": "Do not feed while oxygen is low.",
        "ta": "ஆக்சிஜன் குறைவாக இருக்கும்போது தீவனம் போடாதீர்கள்.",
        "te": "ఆక్సిజన్ తక్కువగా ఉన్నప్పుడు మేత వేయకండి.",
        "hi": "ऑक्सीजन कम होने पर चारा न दें।",
    },
    "feed_week": {
        "en": "You recorded {kg} kg of feed in the last 7 days.",
        "ta": "கடந்த 7 நாட்களில் {kg} கிலோ தீவனம் பதிவாகியுள்ளது.",
        "te": "గత 7 రోజుల్లో {kg} కిలోల మేత నమోదైంది.",
        "hi": "पिछले 7 दिनों में {kg} किलो चारा दर्ज हुआ।",
    },
    "feed_none": {
        "en": "No feeding was recorded in the last 7 days.",
        "ta": "கடந்த 7 நாட்களில் தீவனப் பதிவு இல்லை.",
        "te": "గత 7 రోజుల్లో మేత నమోదు లేదు.",
        "hi": "पिछले 7 दिनों में चारे का कोई रिकॉर्ड नहीं है।",
    },
    "feed_amount_unknown": {
        "en": "I cannot give a feed quantity: that needs a sampled body weight, which is not "
        "recorded. Go by the check tray, or ask your officer to sample.",
        "ta": "தீவன அளவைச் சொல்ல முடியாது: அதற்கு மாதிரி எடை தேவை; அது பதிவாகவில்லை. "
        "தீவனத் தட்டைப் பார்த்து முடிவு செய்யுங்கள், அல்லது மாதிரி எடுக்க அதிகாரியைக் கேளுங்கள்.",
        "te": "మేత పరిమాణం చెప్పలేను: దానికి నమూనా బరువు కావాలి, అది నమోదు కాలేదు. "
        "చెక్ ట్రే చూసి నిర్ణయించండి, లేదా నమూనా తీయమని అధికారిని అడగండి.",
        "hi": "चारे की मात्रा नहीं बता सकता: इसके लिए नमूना वज़न चाहिए, जो दर्ज नहीं है। "
        "चेक ट्रे देखकर तय करें या अधिकारी से नमूना लेने को कहें।",
    },
    "deaths_week": {
        "en": "{count} deaths were recorded in the last 7 days.",
        "ta": "கடந்த 7 நாட்களில் {count} இறப்புகள் பதிவாகியுள்ளன.",
        "te": "గత 7 రోజుల్లో {count} మరణాలు నమోదయ్యాయి.",
        "hi": "पिछले 7 दिनों में {count} मौतें दर्ज हुईं।",
    },
    "deaths_none": {
        "en": "No mortality check was recorded in the last 7 days.",
        "ta": "கடந்த 7 நாட்களில் இறப்புப் பதிவு இல்லை.",
        "te": "గత 7 రోజుల్లో మరణాల నమోదు లేదు.",
        "hi": "पिछले 7 दिनों में मृत्यु की कोई जाँच दर्ज नहीं है।",
    },
    "deaths_action": {
        "en": "I cannot diagnose disease. Count the dead animals, remove them, and keep "
        "a few fresh ones on ice for a lab test.",
        "ta": "நோயை என்னால் கண்டறிய முடியாது. இறந்தவற்றை எண்ணி அகற்றுங்கள்; "
        "ஆய்வகச் சோதனைக்குச் சிலவற்றைப் பனிக்கட்டியில் வையுங்கள்.",
        "te": "నేను వ్యాధిని నిర్ధారించలేను. చనిపోయిన వాటిని లెక్కించి తొలగించండి; "
        "ల్యాబ్ పరీక్ష కోసం కొన్నింటిని మంచులో ఉంచండి.",
        "hi": "मैं रोग की पहचान नहीं कर सकता। मरे हुए जीव गिनकर हटाएँ और लैब जाँच के लिए "
        "कुछ ताज़े नमूने बर्फ पर रखें।",
    },
    "crop_day": {
        "en": "This crop is on day {day}.",
        "ta": "இந்தப் பயிர் {day}-வது நாளில் உள்ளது.",
        "te": "ఈ పంట {day}వ రోజులో ఉంది.",
        "hi": "इस फसल का {day}वाँ दिन है।",
    },
    "crop_none": {
        "en": "No active crop is recorded for this pond.",
        "ta": "இந்தக் குளத்தில் நடப்புப் பயிர் பதிவாகவில்லை.",
        "te": "ఈ చెరువుకు ప్రస్తుత పంట నమోదు కాలేదు.",
        "hi": "इस तालाब में कोई चालू फसल दर्ज नहीं है।",
    },
    "harvest_unknown": {
        "en": "I cannot predict a harvest date or price: body weight samples and market prices are "
        "not recorded.",
        "ta": "அறுவடை நாள் அல்லது விலையைக் கணிக்க முடியாது: மாதிரி எடையும் சந்தை விலையும் "
        "பதிவாகவில்லை.",
        "te": "కోత తేదీ లేదా ధర చెప్పలేను: నమూనా బరువులు, మార్కెట్ ధరలు నమోదు కాలేదు.",
        "hi": "कटाई की तारीख या कीमत नहीं बता सकता: नमूना वज़न और बाज़ार भाव दर्ज नहीं हैं।",
    },
    "risk": {
        "en": "Stress risk is {level} ({percent}%).",
        "ta": "அழுத்த ஆபத்து: {level} ({percent}%).",
        "te": "ఒత్తిడి ప్రమాదం: {level} ({percent}%).",
        "hi": "तनाव का जोखिम: {level} ({percent}%)।",
    },
    "level_critical": {"en": "critical", "ta": "மிக அதிகம்", "te": "తీవ్రం", "hi": "गंभीर"},
    "level_high": {"en": "high", "ta": "அதிகம்", "te": "ఎక్కువ", "hi": "अधिक"},
    "level_medium": {"en": "medium", "ta": "நடுத்தரம்", "te": "మధ్యస్థం", "hi": "मध्यम"},
    "level_low": {"en": "low", "ta": "குறைவு", "te": "తక్కువ", "hi": "कम"},
    "risk_unknown": {
        "en": "Risk cannot be scored without a recent oxygen reading.",
        "ta": "சமீபத்திய ஆக்சிஜன் அளவீடு இல்லாமல் ஆபத்தைக் கணிக்க முடியாது.",
        "te": "ఇటీవలి ఆక్సిజన్ కొలత లేకుండా ప్రమాదాన్ని అంచనా వేయలేను.",
        "hi": "हाल की ऑक्सीजन माप के बिना जोखिम नहीं बताया जा सकता।",
    },
    "alerts": {
        "en": "Open alerts: {count}.",
        "ta": "திறந்த எச்சரிக்கைகள்: {count}.",
        "te": "తెరిచి ఉన్న హెచ్చరికలు: {count}.",
        "hi": "खुली चेतावनियाँ: {count}।",
    },
    "not_measured": {
        "en": "Not measured recently: {names}.",
        "ta": "சமீபத்தில் அளவிடப்படவில்லை: {names}.",
        "te": "ఇటీవల కొలవలేదు: {names}.",
        "hi": "हाल में नहीं मापा गया: {names}।",
    },
    "treatment": {
        "en": "I do not recommend medicines, chemicals or doses. A wrong one can kill stock and "
        "leave residues. Ask your extension officer or a fisheries lab first.",
        "ta": "மருந்து, ரசாயனம் அல்லது அளவை நான் பரிந்துரைப்பதில்லை. தவறானது இறால், மீன்களைக் "
        "கொல்லலாம். முதலில் விரிவாக்க அதிகாரியிடம் அல்லது மீன்வள ஆய்வகத்தில் கேளுங்கள்.",
        "te": "మందులు, రసాయనాలు లేదా మోతాదులను నేను సూచించను. తప్పుడు వాడకం రొయ్యలు, చేపలను "
        "చంపవచ్చు. ముందుగా విస్తరణ అధికారిని లేదా మత్స్య ల్యాబ్‌ను అడగండి.",
        "hi": "मैं दवा, रसायन या खुराक नहीं सुझाता। गलत इस्तेमाल से मछली और झींगे मर सकते हैं। "
        "पहले विस्तार अधिकारी या मत्स्य लैब से पूछें।",
    },
    "call_officer": {
        "en": "Contact your extension officer now.",
        "ta": "உங்கள் விரிவாக்க அதிகாரியை உடனே தொடர்பு கொள்ளுங்கள்.",
        "te": "మీ విస్తరణ అధికారిని వెంటనే సంప్రదించండి.",
        "hi": "अपने विस्तार अधिकारी से तुरंत संपर्क करें।",
    },
    "choose_pond": {
        "en": "Choose a pond so I can answer from its records.",
        "ta": "ஒரு குளத்தைத் தேர்ந்தெடுங்கள்; அதன் பதிவுகளை வைத்துப் பதில் சொல்கிறேன்.",
        "te": "ఒక చెరువును ఎంచుకోండి; దాని నమోదుల ఆధారంగా సమాధానం ఇస్తాను.",
        "hi": "एक तालाब चुनें, ताकि मैं उसके रिकॉर्ड से उत्तर दे सकूँ।",
    },
}  # fmt: skip


def phrase(key: str, lang: str, **values: object) -> str:
    text = _PHRASES[key][lang].format(**values)
    # A unitless reading ("pH: 7.9  (…)") leaves a double space.
    return " ".join(text.split())
