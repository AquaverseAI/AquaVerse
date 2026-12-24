import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/preferences/app_preferences.dart';
import '../../core/providers/providers.dart';
import '../../core/session/session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/voice/speech.dart';
import '../../shared/format.dart';
import '../../shared/widgets/common.dart';

/// Fills the screen, scrolls when text is large, and keeps [footer] in reach.
class StepPage extends StatelessWidget {
  const StepPage({super.key, required this.children, this.footer, this.canGoBack = true});

  final List<Widget> children;
  final Widget? footer;
  final bool canGoBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: canGoBack && context.canPop() ? AppBar() : null,
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: children),
          ),
          if (footer != null)
            Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: footer),
        ],
      ),
    ),
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0B2F45);
    return Scaffold(
      backgroundColor: const Color(0xFF0B6E7F),
      // The picture is light in both themes.
      body: AnnotatedRegion(
        value: AppTheme.systemBars(Brightness.light),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/images/splash_background.png', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Color(0xE6E9F6F4), Color(0x00E9F6F4)],
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l.welcomeTitle,
                                style: context.texts.headlineMedium!.copyWith(
                                  color: ink,
                                  fontSize: 30,
                                ),
                                // Already large; more would split Tamil words.
                                textScaler: MediaQuery.textScalerOf(
                                  context,
                                ).clamp(maxScaleFactor: 1.2),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                context.l.welcomeBody,
                                style: context.texts.bodyLarge!.copyWith(color: ink),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: ink,
                                  minimumSize: const Size.fromHeight(56),
                                ),
                                onPressed: () => context.push('/onboarding/language'),
                                child: Text(context.l.getStarted),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A large single-choice row.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Panel(
        color: selected ? context.colors.primaryContainer : null,
        onTap: onTap,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 16)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.texts.titleLarge),
                  if (subtitle != null) Text(subtitle!, style: context.texts.bodyMedium),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? context.colors.primary : context.colors.outline,
            ),
          ],
        ),
      ),
    ),
  );
}

class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    return StepPage(
      footer: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => context.push('/onboarding/about'),
          child: Text(context.l.continueBtn),
        ),
      ),
      children: [
        Text(context.l.languageTitle, style: context.texts.headlineMedium),
        const SizedBox(height: 20),
        for (final MapEntry(key: code, value: name) in languageNames.entries)
          ChoiceRow(
            title: name,
            selected: code == language,
            onTap: () => ref.read(languageProvider.notifier).set(code),
          ),
        const SizedBox(height: 8),
        Text(context.l.languageNote, style: context.texts.bodySmall),
      ],
    );
  }
}

/// What the app does, read aloud on request for people who would rather listen.
class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  late final _speech = ref.read(speechOutputProvider.notifier);

  @override
  void deactivate() {
    Future.microtask(_speech.stop);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final points = [
      (Icons.photo_camera_outlined, l.intro1),
      (Icons.water_outlined, l.intro2),
      (Icons.mic_none_rounded, l.intro3),
    ];
    return StepPage(
      footer: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => context.push('/onboarding/role'),
          child: Text(l.continueBtn),
        ),
      ),
      children: [
        Text(l.introTitle, style: context.texts.headlineMedium),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ListenButton([for (final p in points) p.$2].join(' ')),
        ),
        const SizedBox(height: 28),
        for (final (icon, text) in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 30, color: context.colors.primary),
                const SizedBox(width: 16),
                Expanded(child: Text(text, style: context.texts.bodyLarge)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Only changes the wording of the sign-in page. What an account may open is
/// decided by the server.
class RoleScreen extends ConsumerStatefulWidget {
  const RoleScreen({super.key});

  @override
  ConsumerState<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends ConsumerState<RoleScreen> {
  String? _role;

  @override
  Widget build(BuildContext context) {
    Widget picture(String name) => ClipOval(
      child: Image.asset('assets/images/$name.png', width: 64, height: 64, cacheWidth: 192),
    );
    return StepPage(
      footer: BusyButton(
        label: context.l.continueBtn,
        onPressed: _role == null
            ? null
            : () async {
                await ref.read(onboardingFlagsProvider).setSelectedRole(_role!);
                await ref.read(sessionProvider.notifier).completeIntroduction();
              },
      ),
      children: [
        Text(context.l.roleTitle, style: context.texts.headlineMedium),
        const SizedBox(height: 20),
        ChoiceRow(
          title: context.l.roleFarmer,
          subtitle: context.l.roleFarmerHint,
          leading: picture('orb_farmer'),
          selected: _role == 'farmer',
          onTap: () => setState(() => _role = 'farmer'),
        ),
        ChoiceRow(
          title: context.l.roleOfficer,
          subtitle: context.l.roleOfficerHint,
          leading: picture('orb_officer'),
          selected: _role == 'officer',
          onTap: () => setState(() => _role = 'officer'),
        ),
        if (_role == 'officer') ...[
          const SizedBox(height: 8),
          Text(context.l.officerNote, style: context.texts.bodyMedium),
        ],
      ],
    );
  }
}
