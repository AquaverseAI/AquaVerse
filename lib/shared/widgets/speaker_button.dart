import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/bhashini_tts_service.dart';
import '../../core/theme/app_spacing.dart';

class SpeakerButton extends ConsumerWidget {
  final String textToSpeak;
  final double size;
  final Color? color;
  final String? languageCode;
  const SpeakerButton({
    super.key,
    required this.textToSpeak,
    this.size = AppIconSize.lg,
    this.color,
    this.languageCode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = languageCode ?? Localizations.localeOf(context).languageCode;
    final tamil = lang == 'ta';
    return IconButton(
      icon: Icon(Icons.volume_up_rounded, size: size, color: color),
      tooltip: tamil ? 'உரையை வாசிக்க' : 'Read aloud',
      onPressed: textToSpeak.trim().isEmpty
          ? null
          : () async {
              final ok = await ref
                  .read(bhashiniTtsServiceProvider)
                  .speakText(text: textToSpeak, langCode: lang);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      tamil
                          ? 'குரல் கிடைக்கவில்லை. மொழி குரலை நிறுவவும்.'
                          : 'Speech unavailable. Check installed language voices.',
                    ),
                  ),
                );
              }
            },
    );
  }
}
