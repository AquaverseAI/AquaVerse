import 'package:dio/dio.dart' show Options;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/format.dart';
import '../config/environment_config.dart';
import '../data/parameters.dart';
import '../models/models.dart';
import '../network/api_failure.dart';
import '../providers/providers.dart';
import 'on_device_model.dart';

/// Topics of the built-in guide, safety-critical ones first.
enum GuideTopic {
  treatment([
    'medicine', 'antibiotic', 'chemical', 'dose', 'treat', 'drug', 'probiotic', //
    'மருந்து', 'சிகிச்சை', 'மருத்துவ', 'మందు', 'చికిత్స', 'दवा', 'इलाज', 'उपचार',
  ]),
  deaths([
    'dead', 'dying', 'death', 'mortality', 'die', 'disease', 'sick', 'white spot', //
    'இறந்', 'இறப்பு', 'சாவு', 'நோய்', 'செத்த', 'చనిపో', 'మరణ', 'వ్యాధి', 'मर', 'मौत', 'रोग',
    'बीमार',
  ]),
  feed([
    'feed', 'food', 'fcr', //
    'தீவன', 'உணவு', 'మేత', 'ఆహార', 'चारा', 'दाना', 'फ़ीड', 'फीड',
  ]),
  oxygen([
    'oxygen', 'aerat', 'gasping', 'surface', //
    'ஆக்சிஜன', 'ஆக்ஸிஜன', 'பிராணவாயு', 'ஏரேட்ட', 'காற்றோட்ட', 'ఆక్సిజన', 'ఏరేటర', 'ऑक्सीजन',
    'एरेटर',
  ]),
  ammonia([
    'ammonia', 'smell', //
    'அம்மோனியா', 'நாற்ற', 'అమ్మోనియా', 'వాసన', 'अमोनिया', 'बदबू',
  ]),
  harvest([
    'harvest', 'sell', 'price', //
    'அறுவடை', 'விலை', 'కోత', 'పట్టుబడి', 'ధర', 'कटाई', 'कीमत',
  ]),
  water([
    'water', 'ph', 'salin', 'temperature', 'rain', //
    'தண்ணீர்', 'நீர்', 'உப்பு', 'வெப்ப', 'மழை', 'నీరు', 'నీటి', 'ఉప్పు', 'ఉష్ణ', 'వర్ష', 'पानी',
    'खार', 'तापमान', 'बारिश',
  ]);

  const GuideTopic(this._words);

  final List<String> _words;

  static final _ascii = RegExp(r'^[ -~]+$');

  static GuideTopic? classify(String question) {
    final q = question.toLowerCase();
    for (final topic in values) {
      for (final word in topic._words) {
        // Short Latin words need a boundary: "ph" is inside "phone".
        if (_ascii.hasMatch(word) ? RegExp('\\b$word').hasMatch(q) : q.contains(word)) return topic;
      }
    }
    return null;
  }

  String title(AppLocalizations l) => switch (this) {
        treatment => l.guideTreatmentTitle,
        deaths => l.guideDeathsTitle,
        feed => l.guideFeedTitle,
        oxygen => l.guideOxygenTitle,
        ammonia => l.guideAmmoniaTitle,
        harvest => l.guideHarvestTitle,
        water => l.guideWaterTitle,
      };

  String body(AppLocalizations l) => switch (this) {
        treatment => l.guideTreatment,
        deaths => l.guideDeaths,
        feed => l.guideFeed,
        oxygen => l.guideOxygen,
        ammonia => l.guideAmmonia,
        harvest => l.guideHarvest,
        water => l.guideWater,
      };

  Parameter? get parameter => switch (this) {
        oxygen || deaths || feed => Parameter.oxygen,
        ammonia => Parameter.ammonia,
        water => Parameter.ph,
        _ => null,
      };
}

/// An answer without the network: the pond's last saved readings, what they
/// mean against the limits, and the built-in guide. It never estimates a value.
AssistantAnswer answerOffline(
  String question,
  PondSummary? pond,
  AppLocalizations l,
  DateTime now,
) {
  final topic = GuideTopic.classify(question);
  final lines = <String>[];
  final facts = <AnswerFact>[];
  final missing = <String>[];
  var urgent = false;

  if (pond != null) {
    if (pond.hasSimulatedData) lines.add('${l.simulatedBanner}.');
    final wanted = topic == null ? [Parameter.oxygen, Parameter.ph] : [?topic.parameter];
    for (final parameter in wanted) {
      final reading = pond.latest[parameter.key];
      if (reading == null) {
        missing.add(parameter.key);
        continue;
      }
      facts.add(AnswerFact(
        key: parameter.key,
        value: reading.value,
        unit: parameter.unit,
        source: reading.source,
        recordedAt: reading.recordedAt,
      ));
      lines.add(l.localReading(
        pond.pond.name,
        parameter.label(l),
        parameter.format(reading.value),
        l.ago(reading.recordedAt, now),
      ));
      if (now.difference(reading.recordedAt) > PondSummary.freshFor) {
        lines.add(l.localStale);
      } else if (parameter == Parameter.oxygen) {
        final species = Species.of(pond.pond.species);
        if (reading.value < species.oxygenLimit) {
          urgent = true;
          lines.add(l.oxygenBelowLimit(trim(species.oxygenLimit), species.label(l)));
        }
      }
    }
    if (topic == null) lines.add(l.statusLine(pond.statusAt(now)));
  }
  if (topic != null) lines.add(topic.body(l));
  if (lines.isEmpty) lines.add(l.helpNote);

  return AssistantAnswer(
    answer: lines.join('\n'),
    topic: topic?.name ?? 'status',
    facts: facts,
    missing: missing,
    contactOfficer: urgent || topic == GuideTopic.treatment || topic == GuideTopic.deaths,
    composedBy: 'device',
  );
}

final _number = RegExp(r'\d+(?:\.\d+)?');

/// Whether [text] contains no number that [source] does not.
bool usesOnlyNumbersFrom(String text, String source) {
  Set<double> numbers(String s) =>
      {for (final m in _number.allMatches(s)) double.parse(m.group(0)!)};
  return numbers(source).containsAll(numbers(text));
}

/// Asks the server, and answers on the phone when it cannot be reached.
class Assistant {
  const Assistant(this._ref);

  final Ref _ref;

  Future<AssistantAnswer> ask({
    required String question,
    required String language,
    required AppLocalizations l,
    PondSummary? pond,
    List<({String question, String answer})> history = const [],
  }) async {
    try {
      return await _ref.read(apiClientProvider).chat({
        'message': question,
        'language': language,
        'pond_id': ?pond?.pond.id,
        'history': [
          for (final turn in history) ...[
            {'role': 'user', 'content': turn.question},
            {'role': 'assistant', 'content': turn.answer},
          ],
        ],
      }, Options(receiveTimeout: const Duration(seconds: 60)));
    } on Object catch (e) {
      final failure = ApiFailure.from(e);
      // Offline, or a pond the server has not received yet.
      if (failure.kind != FailureKind.offline &&
          failure.kind != FailureKind.server &&
          failure.kind != FailureKind.notFound) {
        throw failure;
      }
    }
    final draft = answerOffline(question, pond, l, DateTime.now());
    // Gemini Nano is only validated for a few languages, none of them Indian,
    // and medicine or urgent advice is never reworded.
    if (!EnvironmentConfig.usesOnDeviceAi || language != 'en' || draft.contactOfficer) {
      return draft;
    }
    final model = _ref.read(onDeviceModelProvider);
    if (await model.status() != OnDeviceModelStatus.available) return draft;
    final text = (await model.generate(
      'You help shrimp and fish farmers. Using only the notes, answer the question in at most four '
      'short plain sentences. Do not add facts, numbers, medicines or doses that are not in the '
      'notes. If the notes do not answer it, say so.\n\nNotes:\n${draft.answer}\n\n'
      'Question: $question',
    ))
        ?.trim();
    if (text == null || text.isEmpty || !usesOnlyNumbersFrom(text, draft.answer)) return draft;
    return AssistantAnswer(
      answer: text,
      topic: draft.topic,
      facts: draft.facts,
      missing: draft.missing,
      contactOfficer: draft.contactOfficer,
      composedBy: 'nano',
    );
  }
}

final assistantProvider = Provider<Assistant>(Assistant.new);
