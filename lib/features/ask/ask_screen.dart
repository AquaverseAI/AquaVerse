import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/assistant/assistant.dart';
import '../../core/data/parameters.dart';
import '../../core/models/models.dart';
import '../../core/network/api_failure.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/session/session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/voice/speech.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';
import '../shell/shell.dart';

class _Turn {
  _Turn(this.question, this.pondId, this.language);

  final String question;
  final String? pondId;
  final String language;
  AssistantAnswer? answer;
  ApiFailure? failure;
}

/// Questions by voice or text. The conversation is kept in memory only.
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key});

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  final _question = TextEditingController();
  final _scroll = ScrollController();
  final _turns = <_Turn>[];
  String? _pondId;
  bool _pondChosen = false;
  bool _listening = false;
  bool _asking = false;

  /// Answers to spoken questions are read aloud.
  bool _spoken = false;

  @override
  void dispose() {
    _question.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String text) async {
    final question = text.trim();
    final spoken = _spoken;
    _spoken = false;
    if (question.isEmpty || _asking) return;
    final language = ref.read(languageProvider);
    final turn = _Turn(question, _pondId, language);
    // "And tonight?" needs the turns before it, but only those about this pond.
    final earlier = [
      for (final t in _turns)
        if (t.pondId == _pondId && t.answer != null)
          (question: t.question, answer: t.answer!.answer),
    ];
    Haptic.press.play();
    final l = context.l;
    final pond = _pondId == null ? null : ref.read(pondProvider(_pondId!)).valueOrNull?.value;
    setState(() {
      _asking = true;
      _turns.add(turn);
      _question.clear();
    });
    _toEnd();
    try {
      turn.answer = await ref
          .read(assistantProvider)
          .ask(
            question: question,
            language: language,
            l: l,
            pond: pond,
            history: earlier.skip(max(0, earlier.length - 4)).toList(),
          );
      Haptic.success.play();
    } on ApiFailure catch (e) {
      turn.failure = e;
      Haptic.failure.play();
    } finally {
      if (mounted) {
        setState(() => _asking = false);
        _toEnd();
      }
    }
    if (spoken && mounted && turn.answer != null) {
      await ref.read(speechOutputProvider.notifier).speak(turn.answer!.answer, language);
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  });

  Future<void> _listen() async {
    Haptic.press.play();
    final speech = ref.read(speechInputProvider);
    if (_listening) return speech.stop();
    await ref.read(speechOutputProvider.notifier).stop();
    setState(() => _listening = true);
    final started = await speech.listen(
      language: ref.read(languageProvider),
      onWords: (words, _) => _question.text = words,
      onDone: () {
        if (!mounted) return;
        setState(() => _listening = false);
        _spoken = true;
        _ask(_question.text);
      },
    );
    if (started != ListenStart.listening && mounted) {
      setState(() => _listening = false);
      showMessage(
        context,
        started == ListenStart.refused ? context.l.micRefused : context.l.sttUnavailable,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final isOfficer = ref.watch(sessionProvider.select((s) => s.role)) == UserRole.officer;
    final ponds = ref.watch(sortedPondsProvider).valueOrNull ?? const [];
    // A farmer most likely means the pond in trouble. Set once, so it does not
    // change under a question being typed.
    if (!_pondChosen && !isOfficer && ponds.isNotEmpty) {
      _pondId = ponds.first.value.pond.id;
      _pondChosen = true;
    }
    final suggestions = [l.askOxygen, l.askFeed, l.askDeaths, l.askAmmonia];
    return Scaffold(
      appBar: AppBar(title: Text(l.askTitle), actions: const [ShellActions()]),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: pagePadding,
              children: [
                if (isOfficer || ponds.length > 1) ...[
                  DropdownButtonFormField<String?>(
                    key: ValueKey(ponds.isEmpty),
                    initialValue: _pondId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.pond),
                    items: [
                      DropdownMenuItem(child: Text(l.allPonds)),
                      for (final p in ponds)
                        DropdownMenuItem(
                          value: p.value.pond.id,
                          child: Text(
                            [p.value.pond.name, if (isOfficer) ?p.value.ownerName].join(', '),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) => setState(() {
                      _pondId = id;
                      _pondChosen = true;
                    }),
                  ),
                  const SizedBox(height: 20),
                ],
                if (_turns.isEmpty)
                  for (final text in suggestions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Panel(
                        onTap: () => _ask(text),
                        child: Text(text, style: context.texts.titleMedium),
                      ),
                    ),
                for (final turn in _turns) _TurnView(turn),
              ],
            ),
          ),
          Material(
            color: context.colors.surface,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _question,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _ask,
                      decoration: InputDecoration(
                        hintText: _listening ? l.listening : l.askHint,
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder(
                    valueListenable: _question,
                    builder: (context, text, _) {
                      final canSend = text.text.trim().isNotEmpty && !_listening;
                      return IconButton.filled(
                        constraints: const BoxConstraints.tightFor(width: 56, height: 56),
                        tooltip: canSend
                            ? l.askSend
                            : _listening
                            ? l.stopListening
                            : l.askTapToSpeak,
                        onPressed: _asking ? null : () => canSend ? _ask(text.text) : _listen(),
                        icon: Icon(
                          canSend
                              ? Icons.arrow_upward_rounded
                              : _listening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView(this.turn);

  final _Turn turn;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final answer = turn.answer;
    final failure = turn.failure;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(turn.question, style: context.texts.titleLarge),
          const SizedBox(height: 8),
          if (failure != null)
            Text(l.failure(failure.kind), style: TextStyle(color: context.aqua.critical))
          else if (answer == null)
            ...[
              Semantics(
                liveRegion: true,
                child: Text(l.thinking, style: context.texts.bodyMedium),
              ),
              const SizedBox(height: 8),
              const AnswerLoading(),
            ]
          else
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: SelectableText(answer.answer, style: context.texts.bodyLarge),
                  ),
                  // Feed and deaths can be missing too, but nobody can enter those.
                  if ([for (final m in answer.missing) ?Parameter.of(m)?.label(l)] case final names
                      when names.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      l.missingData(names.join(', ')),
                      style: context.texts.bodyMedium,
                    ),
                  ],
                  if (answer.contactOfficer) ...[
                    const SizedBox(height: 8),
                    Text(l.contactOfficer, style: context.texts.titleSmall),
                  ],
                  if (answer.composedBy == 'device' ||
                      answer.composedBy == 'nano' ||
                      answer.composedBy == 'llm' ||
                      answer.facts.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(switch (answer.composedBy) {
                      'device' => l.fromPhone,
                      'nano' => l.fromNano,
                      'llm' => l.fromAqua,
                      _ => l.fromRecords,
                    }, style: context.texts.bodySmall),
                  ],
                  const SizedBox(height: 10),
                  ListenButton(answer.answer, language: turn.language),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
