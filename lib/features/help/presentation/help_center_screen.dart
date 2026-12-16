import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';

const List<Map<String, String>> _helpFaqsEn = [
  {
    'q': 'How often should I log my pond data?',
    'a': 'Log at least once daily, preferably in the morning. Consistent logging improves AI forecast accuracy significantly.',
  },
  {
    'q': 'What is a safe dissolved oxygen level?',
    'a': 'Dissolved oxygen should be above 4.0 mg/L at all times. Below 3.0 mg/L is critical and requires immediate aeration.',
  },
  {
    'q': 'When should I use Ask Aqua?',
    'a': 'Ask Aqua any time you have a question about your pond. It works best when you have logged regularly and have recent data.',
  },
  {
    'q': 'What does the blind state warning mean?',
    'a': 'Blind state means AI cannot generate reliable advice because no log has been recorded for 3+ days. Log your data to resume alerts.',
  },
  {
    'q': 'How do I sync offline logs?',
    'a': 'Offline logs sync automatically when you reconnect to the internet. You can see pending logs in the Log screen.',
  },
];

const List<Map<String, String>> _helpFaqsTa = [
  {
    'q': 'குளத்துத் தகவல்களை எவ்வளவு அடிக்கடி பதிவு செய்ய வேண்டும்?',
    'a': 'தினமும் குறைந்தது ஒருமுறை, குறிப்பாகக் காலையில் பதிவு செய்யவும். தொடர்ச்சியான பதிவு AI கணிப்பின் துல்லியத்தை மேம்படுத்துகிறது.',
  },
  {
    'q': 'பாதுகாப்பான கரைந்த ஆக்சிஜன் அளவு என்ன?',
    'a': 'கரைந்த ஆக்சிஜன் எப்போதும் 4.0 mg/L-க்கு மேல் இருக்க வேண்டும். 3.0 mg/L-க்குக் கீழ் சென்றால் அது ஆபத்தானது, உடனடியாக காற்றோட்டிகளை இயக்க வேண்டும்.',
  },
  {
    'q': 'அக்வா AI-ஐ எப்போது பயன்படுத்த வேண்டும்?',
    'a': 'உங்கள் குளம் குறித்து ஏதேனும் சந்தேகம் ஏற்படும் போது அக்வா AI-யிடம் கேட்கலாம். சமீபத்திய பதிவுகள் இருந்தால் மிகத் துல்லியமான பதில்கள் கிடைக்கும்.',
  },
  {
    'q': 'தகவல் இடைவெளி (Blind State) எச்சரிக்கை எதனால் ஏற்படுகிறது?',
    'a': '3 நாட்களுக்கு மேலாக குளத்துப் பதிவு செய்யப்படாவிட்டால் இந்த எச்சரிக்கை வரும். மீண்டும் பதிவு செய்தவுடன் AI கணிப்புகள் தொடரும்.',
  },
  {
    'q': 'ஆஃப்லைன் பதிவுகள் எவ்வாறு ஒத்திசைக்கப்படும்?',
    'a': 'இணைய இணைப்பு கிடைத்தவுடன் ஆஃப்லைன் பதிவுகள் தானாகவே மேகக்கணியில் ஒத்திசைக்கப்படும்.',
  },
];

class HelpCenterScreen extends ConsumerStatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  ConsumerState<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends ConsumerState<HelpCenterScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  final Set<int> _expandedFaqs = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isTamil = currentLang == 'ta';

    final sourceFaqs = isTamil ? _helpFaqsTa : _helpFaqsEn;

    final faqs = sourceFaqs
        .where((f) => _query.isEmpty || f['q']!.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(isTamil ? 'உதவி மையம்' : 'Help Center'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search
            TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: isTamil ? 'உதவிக் கட்டுரைகளைத் தேடுங்கள்…' : 'Search help articles…',
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(icon: const Icon(Icons.clear_rounded), onPressed: () { _search.clear(); setState(() => _query = ''); })
                    : null,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 20),

            // Quick links
            Row(
              children: [
                Expanded(child: _QuickAction(icon: Icons.play_circle_rounded, label: isTamil ? 'வீடியோ வழிகாட்டல்' : 'Video Guides', color: AppColors.aqua, onTap: () {})),
                const SizedBox(width: 10),
                Expanded(child: _QuickAction(icon: Icons.headset_mic_rounded, label: isTamil ? 'வாட்ஸ்அப் ஆதரவு' : 'WhatsApp Support', color: AppColors.success, onTap: () {})),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _QuickAction(icon: Icons.phone_rounded, label: isTamil ? 'உதவி எண்' : 'Helpline', color: AppColors.seaGreen, onTap: () {})),
                const SizedBox(width: 10),
                const Expanded(child: SizedBox()),
              ],
            ),
            const SizedBox(height: 20),

            Text(
              isTamil ? 'அடிக்கடி கேட்கப்படும் கேள்விகள்' : 'Frequently Asked Questions',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 10),

            if (faqs.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    isTamil ? 'முடிவுகள் எதுவும் கிடைக்கவில்லை.' : 'No results found.',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              ...faqs.asMap().entries.map((e) {
                final i = e.key;
                final faq = e.value;
                final isExpanded = _expandedFaqs.contains(i);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              if (isExpanded) {
                                _expandedFaqs.remove(i);
                              } else {
                                _expandedFaqs.add(i);
                              }
                            });
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  faq['q']!,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                ),
                              ),
                              Icon(
                                isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                        if (isExpanded) ...[
                          const SizedBox(height: 8),
                          Text(
                            faq['a']!,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
