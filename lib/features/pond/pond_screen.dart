import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data/farm_store.dart';
import '../../core/data/parameters.dart';
import '../../core/database/database.dart';
import '../../core/models/models.dart';
import '../../core/network/api_failure.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/providers/providers.dart';
import '../../core/session/session.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';
import '../../shared/widgets/pond_section.dart';
import '../alerts/alerts_screen.dart';
import '../farmer/photo_screen.dart';
import '../officer/visit_forms.dart';
import '../shell/shell.dart';
import 'oxygen_chart.dart';

/// Everything about one pond, for its farmer and for the officer.
class PondScreen extends ConsumerStatefulWidget {
  const PondScreen({super.key, required this.pondId, this.isTab = false});

  final String pondId;

  /// Shown as a farmer's main tab, not opened from another page.
  final bool isTab;

  @override
  ConsumerState<PondScreen> createState() => _PondScreenState();
}

class _PondScreenState extends ConsumerState<PondScreen> {
  bool get _isOfficer => ref.read(sessionProvider).role == UserRole.officer;

  /// An officer's phone gets a pond's readings when it is opened.
  late bool _loadsHistory = _isOfficer;

  @override
  void initState() {
    super.initState();
    if (_isOfficer) _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      await ref.read(syncEngineProvider).loadPondLogs(widget.pondId);
    } on Object catch (e) {
      // Offline: the readings loaded last time stay on screen.
      if (!mounted || ApiFailure.from(e).kind == FailureKind.offline) return;
      showMessage(context, context.l.updateFailed, haptic: Haptic.failure);
    } finally {
      if (mounted) setState(() => _loadsHistory = false);
    }
  }

  Future<void> _call(String phone) async {
    var placed = false;
    try {
      placed = await launchUrl(Uri(scheme: 'tel', path: phone));
    } on PlatformException {
      // No dialer, as on a tablet.
    }
    if (!placed && mounted) showMessage(context, context.l.callFailed, haptic: Haptic.failure);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final pond = ref.watch(pondProvider(widget.pondId));
    return Scaffold(
      appBar: AppBar(
        title: Text(pond.valueOrNull?.value.pond.name ?? l.pond),
        actions: widget.isTab ? const [ShellActions()] : null,
      ),
      body: PullToUpdate(
        onRefresh: () async {
          await ref.read(syncProvider.notifier).syncNow();
          if (_isOfficer && mounted) await _loadHistory();
        },
        child: ListView(padding: pagePadding, children: [
          AsyncList(
            pond,
            loading: const PondPageLoading(),
            builder: (entry) => entry == null
                ? EmptyState(title: l.failNotFound)
                : _PondBody(
                    entry: entry,
                    now: now,
                    isOfficer: _isOfficer,
                    loadsHistory: _loadsHistory,
                    onCall: _call,
                  ),
          ),
        ]),
      ),
    );
  }
}

class _PondBody extends ConsumerWidget {
  const _PondBody({
    required this.entry,
    required this.now,
    required this.isOfficer,
    required this.loadsHistory,
    required this.onCall,
  });

  final Entry<PondSummary> entry;
  final DateTime now;
  final bool isOfficer;
  final bool loadsHistory;
  final void Function(String phone) onCall;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final summary = entry.value;
    final pond = summary.pond;
    final species = Species.of(pond.species);
    final stored = ref.watch(pondLogsProvider(pond.id));
    final logs = stored.valueOrNull ?? const [];
    // "No readings" may only be said once they have been looked for.
    final isLoading = !stored.hasValue && !stored.hasError || (loadsHistory && logs.isEmpty);
    final alerts = (ref.watch(alertsProvider).valueOrNull ?? const [])
        .where((a) => a.value.pondId == pond.id && !a.value.acked)
        .toList();
    final tasks = (ref.watch(interventionsProvider).valueOrNull ?? const [])
        .where((t) => t.value.pondId == pond.id)
        .take(5)
        .toList();
    final phone = summary.ownerPhone;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (summary.hasSimulatedData) const SimulatedNotice(),
      const SizedBox(height: 12),
      PondHeadline(entry: entry, now: now),
      const SizedBox(height: 16),
      if (isOfficer)
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            onPressed: () => showFormSheet<void>(context, PlanVisitForm(pondId: pond.id)),
            icon: const Icon(Icons.event_outlined),
            label: Text(l.planVisit),
          ),
          OutlinedButton.icon(
            onPressed: () => showFormSheet<void>(context, GiveTaskForm(pondId: pond.id)),
            icon: const Icon(Icons.assignment_outlined),
            label: Text(l.giveTask),
          ),
          if (phone != null)
            OutlinedButton.icon(
              onPressed: () => onCall(phone),
              icon: const Icon(Icons.call_outlined),
              label: Text(l.callFarmer),
            ),
        ])
      else
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () {
              ref.read(photoPondProvider.notifier).state = pond.id;
              context.go('/photo');
            },
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(l.checkPond),
          ),
        ),
      if (alerts.isNotEmpty) ...[
        SectionTitle(l.alertsTitle),
        for (final alert in alerts) AlertPanel(alert, now: now, showPond: false),
      ],
      SectionTitle(l.readings),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          for (final (i, parameter) in Parameter.values.indexed) ...[
            if (i > 0) const Divider(),
            _ReadingRow(parameter, summary.latest[parameter.key], now),
          ],
        ]),
      ),
      SectionTitle(l.oxygenChart),
      Panel(
        child: isLoading
            ? const ChartLoading()
            : OxygenChart(logs: [for (final e in logs) e.value], species: species, now: now),
      ),
      if (entry.state == SyncState.synced) ...[
        SectionTitle(l.forecastTitle),
        _Forecast(pond.id, now, summary.latest[Parameter.oxygen.key]),
      ],
      SectionTitle(l.riskTitle),
      _Risk(summary, now),
      SectionTitle(l.photosTitle),
      _Photos(pond.id, isSent: entry.state == SyncState.synced),
      // Nobody enters these any more; entries from before are still counted.
      if (summary.feedKg7d != null || summary.deaths7d != null) ...[
        const SizedBox(height: 28),
        Wrap(spacing: 32, runSpacing: 12, children: [
          if (summary.feedKg7d case final kg?) _Figure(l.feed7d, '${trim(kg)} kg'),
          if (summary.deaths7d case final count?) _Figure(l.deaths7d, '$count'),
        ]),
      ],
      if (tasks.isNotEmpty) ...[
        SectionTitle(l.tasksForPond),
        for (final task in tasks) TaskPanel(task, canResolve: !isOfficer),
      ],
      SectionTitle(l.history),
      if (isLoading)
        const RowsLoading()
      else
        _History(pondId: pond.id, logs: logs, now: now),
    ]);
  }
}

/// The drawing with the oxygen figure and what it means.
class PondHeadline extends StatelessWidget {
  const PondHeadline({super.key, required this.entry, required this.now});

  final Entry<PondSummary> entry;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final summary = entry.value;
    final status = summary.statusAt(now);
    final oxygen = summary.latest[Parameter.oxygen.key];
    final isFresh = oxygen != null && now.difference(oxygen.recordedAt) <= PondSummary.freshFor;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: context.colors.surface,
          child: PondSection(summary: summary, now: now),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (oxygen != null)
            Text(
              Parameter.oxygen.format(oxygen.value),
              style: context.texts.displayMedium!.copyWith(
                fontSize: 34,
                color: isFresh ? null : context.colors.onSurfaceVariant,
              ),
            ),
          StatusLabel(status),
        ],
      ),
      if (oxygen != null)
        Text(
          '${l.oxygen}, ${l.ago(oxygen.recordedAt, now)}, ${l.source(oxygen.source)}',
          style: context.texts.bodySmall,
        ),
      const SizedBox(height: 8),
      Text(l.pondLine(summary, now), style: context.texts.bodyLarge),
      SendState(entry.state),
    ]);
  }
}

class _ReadingRow extends StatelessWidget {
  const _ReadingRow(this.parameter, this.reading, this.now);

  final Parameter parameter;
  final Reading? reading;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final r = reading;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(parameter.label(l), style: context.texts.titleMedium),
            if (r != null)
              Text(
                '${l.ago(r.recordedAt, now)}, ${l.source(r.source)}',
                style: context.texts.bodySmall,
              ),
          ]),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            r == null ? l.notMeasured : parameter.format(r.value),
            textAlign: TextAlign.end,
            style: r == null
                ? context.texts.bodyMedium!.copyWith(color: context.colors.onSurfaceVariant)
                : context.texts.titleLarge,
          ),
        ),
      ]),
    );
  }
}

class _Forecast extends ConsumerWidget {
  const _Forecast(this.pondId, this.now, this.measured);

  final String pondId;
  final DateTime now;
  final Reading? measured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final forecast = ref.watch(oxygenForecastProvider(pondId));
    if (forecast.isLoading && !forecast.hasValue) return const TextLoading();
    final ahead = [
      for (final p in forecast.valueOrNull?.points ?? const <ForecastPoint>[])
        if (p.forecastedAt.isAfter(now) &&
            p.forecastedAt.isBefore(now.add(const Duration(hours: 24))))
          p,
    ];
    if (forecast.hasError || ahead.isEmpty) {
      return Text(l.forecastNone, style: context.texts.bodyMedium);
    }
    final low = ahead.reduce((a, b) => b.p50 < a.p50 ? b : a);
    // The estimate knows past days only. Once the pond is below it, a farmer
    // would read it as "it will be fine".
    if (measured case Reading(:final value, :final recordedAt)
        when value < low.p50 && now.difference(recordedAt) <= const Duration(hours: 24)) {
      return Text(l.forecastBelow, style: context.texts.bodyLarge);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        l.forecastRange(trim(low.p10), trim(low.p90), context.time(low.forecastedAt)),
        style: context.texts.titleLarge,
      ),
      const SizedBox(height: 4),
      Text(l.forecastNote, style: context.texts.bodySmall),
    ]);
  }
}

class _Risk extends StatelessWidget {
  const _Risk(this.summary, this.now);

  final PondSummary summary;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final level = summary.isStaleAt(now) ? null : summary.risk.level;
    final known = switch (level) {
      'low' => (l.riskLow, context.aqua.good),
      'medium' || 'moderate' => (l.riskMedium, context.aqua.watch),
      'high' || 'critical' => (l.riskHigh, context.aqua.critical),
      _ => null,
    };
    if (known == null) return Text(l.riskNone, style: context.texts.bodyMedium);
    final score = summary.risk.score;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        score == null ? known.$1 : '${known.$1}, ${(score * 100).round()}%',
        style: context.texts.titleLarge!.copyWith(color: known.$2),
      ),
      const SizedBox(height: 4),
      Text(l.riskNote, style: context.texts.bodySmall),
    ]);
  }
}

/// Photos of the water, each with what the sensors measured at that moment.
class _Photos extends ConsumerWidget {
  const _Photos(this.pondId, {required this.isSent});

  final String pondId;

  /// Whether the server has this pond yet.
  final bool isSent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final waiting = [
      for (final p in ref.watch(photosProvider).valueOrNull ?? const <PhotoUpload>[])
        if (p.pondId == pondId) p,
    ];
    final sent = isSent ? ref.watch(pondPhotosProvider(pondId)) : null;
    final photos = sent?.valueOrNull ?? const <PondPhoto>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final photo in waiting)
        _PhotoPanel(
          image: _photo(context, File(photo.filePath)),
          takenAt: photo.createdAt,
          below: SendState(photo.rejected ? SyncState.rejected : SyncState.pending),
        ),
      for (final photo in photos)
        _PhotoPanel(
          key: ValueKey(photo.mediaId),
          image: _SentPhoto(photo),
          takenAt: photo.takenAt,
          below: Text(
            photo.readings.isEmpty
                ? l.photoNoReadings
                : [
                    for (final p in Parameter.values)
                      if (photo.readings[p.key] case final r?) '${p.label(l)} ${p.format(r.value)}',
                  ].join(', '),
            style: context.texts.bodyMedium,
          ),
        ),
      if (sent != null && sent.isLoading && !sent.hasValue)
        const PhotosLoading()
      else if (sent != null && sent.hasError)
        Text(l.photosFailed, style: context.texts.bodyMedium)
      else if (waiting.isEmpty && photos.isEmpty)
        Text(l.photosEmpty, style: context.texts.bodyMedium),
    ]);
  }

}

const _photoSize = 96.0;

/// Decoded at the size it is shown: a full photo would make scrolling stutter.
Widget _photo(BuildContext context, File file) => Image.file(
      file,
      fit: BoxFit.cover,
      cacheWidth: (_photoSize * 1.5 * MediaQuery.devicePixelRatioOf(context)).round(),
      errorBuilder: (context, _, _) => const _NoPhoto(),
    );

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) => Center(
        child: Icon(Icons.broken_image_outlined, color: context.colors.onSurfaceVariant),
      );
}

/// From this phone when it has the photo, otherwise downloaded once.
class _SentPhoto extends ConsumerStatefulWidget {
  const _SentPhoto(this.photo);

  final PondPhoto photo;

  @override
  ConsumerState<_SentPhoto> createState() => _SentPhotoState();
}

class _SentPhotoState extends ConsumerState<_SentPhoto> {
  File? _file;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  /// A link works for a few minutes only, so a new one is worth another try.
  @override
  void didUpdateWidget(_SentPhoto old) {
    super.didUpdateWidget(old);
    if (_failed && old.photo.url != widget.photo.url) _open();
  }

  Future<void> _open() async {
    final PondPhoto(:mediaId, :url) = widget.photo;
    try {
      final file = await ref.read(sentPhotosProvider).open(mediaId, url);
      if (mounted) setState(() => _file = file);
    } on Object catch (e) {
      if (!mounted) return;
      ref.read(reportProvider)('a photo was not downloaded', e.runtimeType);
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => switch (_file) {
        final file? => _photo(context, file),
        null when _failed => const _NoPhoto(),
        null => const Loading(child: Bone(height: _photoSize, radius: 0)),
      };
}

class _PhotoPanel extends StatelessWidget {
  const _PhotoPanel({super.key, required this.image, required this.takenAt, required this.below});

  final Widget image;
  final DateTime takenAt;
  final Widget below;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Panel(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox.square(dimension: _photoSize, child: ExcludeSemantics(child: image)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.dateTime(takenAt), style: context.texts.titleSmall),
                const SizedBox(height: 4),
                below,
              ]),
            ),
          ]),
        ),
      );
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: context.texts.bodySmall),
        Text(value, style: context.texts.titleLarge),
      ]);
}

/// The latest entries of every kind, newest first.
class _History extends ConsumerWidget {
  const _History({required this.pondId, required this.logs, required this.now});

  final String pondId;
  final List<Entry<PondLog>> logs;
  final DateTime now;

  static const _shown = 15;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final feeding = ref.watch(pondFeedingProvider(pondId)).valueOrNull ?? const [];
    final deaths = ref.watch(pondMortalityProvider(pondId)).valueOrNull ?? const [];
    final items = <(DateTime, IconData, String, String, SyncState)>[
      for (final e in logs.take(_shown))
        (
          e.value.recordedAt,
          Icons.water_drop_outlined,
          [
            for (final p in Parameter.values)
              if (e.value.value(p.key) case final v?) '${p.label(l)} ${p.format(v)}',
          ].join(', '),
          [l.source(e.value.source), ?e.value.notes].join(', '),
          e.state,
        ),
      for (final e in feeding.take(_shown))
        (
          e.value.recordedAt,
          Icons.grain,
          '${l.sectionFeed} ${trim(e.value.quantityKg)} kg',
          [
            if (e.value.trayStatus case final t?) '${l.tray}: ${l.trayName(t)}',
            l.source(e.value.source),
          ].join(', '),
          e.state,
        ),
      for (final e in deaths.take(_shown))
        (
          e.value.recordedAt,
          Icons.remove_circle_outline,
          '${l.sectionDeaths} ${e.value.count}',
          [?e.value.signs, l.source(e.value.source)].join(', '),
          e.state,
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    if (items.isEmpty) return Text(l.historyEmpty, style: context.texts.bodyMedium);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(children: [
        for (final (i, (at, icon, title, detail, state)) in items.take(_shown).indexed) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 22, color: context.colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title.isEmpty ? l.notes : title, style: context.texts.titleSmall),
                  Text('${context.dateTime(at)}, $detail', style: context.texts.bodySmall),
                  SendState(state),
                ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}
