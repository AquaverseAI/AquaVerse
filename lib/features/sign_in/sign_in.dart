import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/environment_config.dart';
import '../../core/models/models.dart';
import '../../core/network/api_failure.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/providers/providers.dart';
import '../../core/session/session.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../launch/introduction.dart';

/// An Indian mobile number in E.164, or null.
String? toE164(String input) {
  var digits = input.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
  if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return RegExp(r'^[6-9]\d{9}$').hasMatch(digits) ? '+91$digits' : null;
}

/// The code request in progress. Kept in memory only.
class CodeRequest {
  CodeRequest(this.phone, this.sent)
    : resendAt = DateTime.now().add(Duration(seconds: sent.resendAfterSeconds));

  final String phone;
  final OtpRequested sent;
  final DateTime resendAt;
}

final codeRequestProvider = StateProvider<CodeRequest?>((_) => null);

class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final phone = toE164(_phone.text);
    if (phone == null) return setState(() => _error = context.l.phoneInvalid);
    setState(() => _error = null);
    try {
      final sent = await ref.read(sessionProvider.notifier).requestCode(phone);
      ref.read(codeRequestProvider.notifier).state = CodeRequest(phone, sent);
      if (mounted) unawaited(context.push('/login/code'));
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = context.l.failure(e.kind));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final expired = ref.watch(sessionProvider).stage == SessionStage.expired;
    final isOfficer = ref.watch(onboardingFlagsProvider).selectedRole == 'officer';
    return StepPage(
      canGoBack: false,
      footer: BusyButton(label: l.sendCode, onPressed: _send),
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/icons/app_icon.png',
                width: 48,
                height: 48,
                cacheWidth: 144,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => showFormSheet<void>(context, const LanguagePicker()),
              icon: const Icon(Icons.translate),
              label: Text(languageNames[ref.watch(languageProvider)]!),
            ),
          ],
        ),
        const SizedBox(height: 28),
        if (expired) ...[
          Panel(color: context.aqua.watchTint, child: Text(l.sessionExpired)),
          const SizedBox(height: 20),
        ],
        Text(l.phoneTitle, style: context.texts.headlineMedium),
        const SizedBox(height: 20),
        TextField(
          controller: _phone,
          autofocus: true,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d +]'))],
          style: context.texts.headlineSmall,
          decoration: InputDecoration(
            labelText: l.phoneLabel,
            prefixText: '+91 ',
            helperText: l.phoneNote,
            errorText: _error,
          ),
          onSubmitted: (_) => _send(),
        ),
        if (isOfficer) ...[
          const SizedBox(height: 20),
          Text(l.officerNote, style: context.texts.bodyMedium),
        ],
      ],
    );
  }
}

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    return Column(
      children: [
        for (final MapEntry(key: code, value: name) in languageNames.entries)
          ChoiceRow(
            title: name,
            selected: code == language,
            onTap: () {
              ref.read(languageProvider.notifier).set(code);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}

class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key});

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> {
  final _code = TextEditingController();
  Timer? _tick;
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final request = ref.read(codeRequestProvider);
    if (request == null || _checking || _code.text.length != 6) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      // The router moves on when the session changes.
      await ref
          .read(sessionProvider.notifier)
          .verifyCode(
            requestId: request.sent.requestId,
            phone: request.phone,
            code: _code.text,
            language: ref.read(languageProvider),
          );
      Haptic.success.play();
      ref.read(codeRequestProvider.notifier).state = null;
    } on ApiFailure catch (e) {
      Haptic.failure.play();
      if (!mounted) return;
      _code.clear();
      setState(
        () => _error = switch (e.kind) {
          FailureKind.signedOut ||
          FailureKind.invalid ||
          FailureKind.notFound => context.l.codeWrong,
          _ => context.l.failure(e.kind),
        },
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _resend(CodeRequest request) async {
    try {
      final sent = await ref.read(sessionProvider.notifier).requestCode(request.phone);
      ref.read(codeRequestProvider.notifier).state = CodeRequest(request.phone, sent);
      if (mounted) setState(() => _error = null);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = context.l.failure(e.kind));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final request = ref.watch(codeRequestProvider);
    if (request == null) {
      return StepPage(children: [EmptyState(title: l.codeWrong)]);
    }
    final wait = request.resendAt.difference(DateTime.now()).inSeconds + 1;
    final demoCode = EnvironmentConfig.current.showsDemoCode ? request.sent.devOtp : null;
    return StepPage(
      footer: BusyButton(
        label: l.verify,
        onPressed: _code.text.length == 6 && !_checking ? _verify : null,
      ),
      children: [
        Text(l.codeTitle, style: context.texts.headlineMedium),
        const SizedBox(height: 6),
        Text(l.codeSentTo(request.phone), style: context.texts.bodyLarge),
        const SizedBox(height: 20),
        Semantics(
          label: l.codeTitle,
          child: TextField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            textAlign: TextAlign.center,
            style: context.texts.displayMedium!.copyWith(letterSpacing: 10),
            decoration: InputDecoration(errorText: _error),
            onChanged: (text) {
              setState(() {});
              if (text.length == 6) _verify();
            },
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: wait > 0 ? null : () => _resend(request),
              child: Text(wait > 0 ? l.resendIn(wait) : l.resend),
            ),
            TextButton(onPressed: () => context.pop(), child: Text(l.changeNumber)),
          ],
        ),
        if (demoCode != null) ...[
          const SizedBox(height: 16),
          Panel(color: context.aqua.watchTint, child: Text(l.demoCode(demoCode))),
        ],
      ],
    );
  }
}

/// Also used from Settings to correct the details later.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.onSaved});

  final VoidCallback onSaved;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final UserProfile? _user = ref.read(sessionProvider).user;
  late final _name = TextEditingController(text: _user?.name);
  late final _village = TextEditingController(text: _user?.village);
  late final _district = TextEditingController(text: _user?.district);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _village.dispose();
    _district.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await ref.read(sessionProvider.notifier).updateProfile({
        'name': _name.text.trim(),
        if (_village.text.trim().isNotEmpty) 'village': _village.text.trim(),
        // An officer's district decides which farms they see, so only an
        // administrator changes it.
        if (_user?.appRole == UserRole.farmer) 'district': _district.text.trim(),
        'preferred_language': ref.read(languageProvider),
      });
      if (mounted) widget.onSaved();
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = context.l.failure(e.kind));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    String? required(String? text) => (text ?? '').trim().isEmpty ? l.required : null;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.profileTitle, style: context.texts.headlineMedium),
          const SizedBox(height: 6),
          Text(l.profileWhy, style: context.texts.bodyMedium),
          const SizedBox(height: 20),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: InputDecoration(labelText: l.name),
            validator: required,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _village,
            decoration: InputDecoration(labelText: l.optional(l.village)),
          ),
          if (_user?.appRole == UserRole.farmer) ...[
            const SizedBox(height: 14),
            TextFormField(
              controller: _district,
              decoration: InputDecoration(labelText: l.district),
              validator: required,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: TextStyle(color: context.aqua.critical)),
          ],
          const SizedBox(height: 20),
          BusyButton(label: l.save, onPressed: _save),
        ],
      ),
    );
  }
}

class ProfileSetupScreen extends StatelessWidget {
  const ProfileSetupScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      StepPage(canGoBack: false, children: [ProfileForm(onSaved: () {})]);
}

class RestrictedScreen extends ConsumerWidget {
  const RestrictedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => StepPage(
    canGoBack: false,
    footer: BusyButton(
      label: context.l.signOut,
      onPressed: ref.read(sessionProvider.notifier).signOut,
    ),
    children: [
      EmptyState(
        title: context.l.restrictedTitle,
        body: context.l.restrictedBody,
        icon: Icons.lock_outline,
      ),
    ],
  );
}
