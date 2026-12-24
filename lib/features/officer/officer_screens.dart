import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/farm_store.dart';
import '../../core/models/models.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/providers/providers.dart';
import '../../core/session/session.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';
import '../../shared/widgets/pond_row.dart';
import '../shell/shell.dart';
import 'visit_forms.dart';

bool _isOverdue(FieldVisit v, DateTime now) =>
    v.status == 'planned' && DateUtils.dateOnly(v.scheduledFor.toLocal()).isBefore(DateUtils.dateOnly(now));

bool _isToday(FieldVisit v, DateTime now) =>
    v.status == 'planned' && DateUtils.isSameDay(v.scheduledFor.toLocal(), now);

class _OfficerPage extends ConsumerWidget {
  const _OfficerPage({
    required this.title,
    required this.builder,
    this.loading = const PondRowsLoading(),
  });

  final String title;
  final Widget loading;
  final List<Widget> Function(List<Entry<PondSummary>> ponds, DateTime now) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: const [ShellActions()]),
      body: PullToUpdate(
        onRefresh: ref.read(syncProvider.notifier).syncNow,
        child: AsyncList(
          ref.watch(sortedPondsProvider),
          loading: ListView(padding: pagePadding, children: [loading]),
          builder: (ponds) => ListView(padding: pagePadding, children: [
            const SyncLine(),
            if (ponds.isEmpty)
              AfterFirstUpdate(
                loading: loading,
                child: EmptyState(
                  title: context.l.noPonds,
                  body: context.l.noPondsOfficer,
                  icon: Icons.water_outlined,
                ),
              )
            else ...[
              if (ponds.any((p) => p.value.hasSimulatedData)) const SimulatedNotice(),
              ...builder(ponds, now),
            ],
          ]),
        ),
      ),
    );
  }
}

Widget _pondRow(BuildContext context, Entry<PondSummary> pond, DateTime now) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PondRow(
        entry: pond,
        now: now,
        showOwner: true,
        onTap: () => context.push('/officer/farms/${pond.value.pond.id}'),
      ),
    );

/// Counts come from the ponds on this phone, so they are right offline too.
class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final visits = ref.watch(visitsProvider).valueOrNull ?? const [];
    final tasks = (ref.watch(interventionsProvider).valueOrNull ?? const [])
        .where((t) => t.value.status == 'open')
        .length;
    return _OfficerPage(
      title: ref.watch(sessionProvider.select((s) => s.user?.district)) ?? l.navOverview,
      loading: const OverviewLoading(),
      builder: (ponds, now) {
        final counts = {
          for (final s in PondStatus.values)
            s: ponds.where((p) => p.value.statusAt(now) == s).length,
        };
        final urgent = ponds
            .where((p) => p.value.statusAt(now) != PondStatus.good)
            .take(4)
            .toList();
        final today = [for (final v in visits) if (_isToday(v.value, now)) v];
        final names = {for (final p in ponds) p.value.pond.id: p.value};
        final figures = [
          (l.countPonds, ponds.length),
          (l.countFarmers, {for (final p in ponds) p.value.ownerPhone ?? p.value.ownerName}.length),
          (l.countVisitsToday, today.length),
          (l.countOverdue, visits.where((v) => _isOverdue(v.value, now)).length),
          (l.countTasks, tasks),
        ];
        return [
          const SizedBox(height: 16),
          _StatusBand(counts),
          const SizedBox(height: 20),
          Wrap(spacing: 28, runSpacing: 14, children: [
            for (final (label, value) in figures)
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$value', style: context.texts.headlineMedium),
                Text(label, style: context.texts.bodySmall),
              ]),
          ]),
          SectionTitle(l.overviewNeeds),
          if (urgent.isEmpty) Text(l.overviewCalm, style: context.texts.bodyLarge),
          for (final pond in urgent) _pondRow(context, pond, now),
          if (today.isNotEmpty) SectionTitle(l.countVisitsToday),
          for (final visit in today) VisitPanel(visit, pond: names[visit.value.pondId], now: now),
        ];
      },
    );
  }
}

/// All ponds as one bar, split by status, with the counts written out.
class _StatusBand extends StatelessWidget {
  const _StatusBand(this.counts);

  final Map<PondStatus, int> counts;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(children: [
              for (final MapEntry(key: status, value: count) in counts.entries)
                if (count > 0)
                  Expanded(
                    flex: count,
                    child: Container(
                      height: 18,
                      margin: const EdgeInsets.only(right: 2),
                      color: context.aqua.ofStatus(status),
                    ),
                  ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 8, children: [
          for (final MapEntry(key: status, value: count) in counts.entries)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: StatusLabel(status)),
              const SizedBox(width: 6),
              Text('$count', style: context.texts.titleMedium),
            ]),
        ]),
      ]);
}

class FarmsScreen extends ConsumerStatefulWidget {
  const FarmsScreen({super.key});

  @override
  ConsumerState<FarmsScreen> createState() => _FarmsScreenState();
}

class _FarmsScreenState extends ConsumerState<FarmsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return _OfficerPage(
      title: l.navFarms,
      builder: (ponds, now) {
        final query = _query.trim().toLowerCase();
        final byOwner = <String, List<Entry<PondSummary>>>{};
        for (final pond in ponds) {
          final p = pond.value;
          final text = [p.ownerName, p.pond.name, p.pond.village].nonNulls.join(' ').toLowerCase();
          if (text.contains(query)) (byOwner[p.ownerName ?? l.notRecorded] ??= []).add(pond);
        }
        final owners = byOwner.keys.toList()..sort();
        return [
          const SizedBox(height: 14),
          TextField(
            onChanged: (text) => setState(() => _query = text),
            decoration: InputDecoration(
              labelText: l.searchFarms,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          if (owners.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 24), child: Text(l.noMatches)),
          for (final owner in owners) ...[
            SectionTitle(owner),
            for (final pond in byOwner[owner]!) _pondRow(context, pond, now),
          ],
        ];
      },
    );
  }
}

class TriageScreen extends StatelessWidget {
  const TriageScreen({super.key});

  @override
  Widget build(BuildContext context) => _OfficerPage(
        title: context.l.navTriage,
        builder: (ponds, now) => [
          const SizedBox(height: 12),
          Text(context.l.triageNote, style: context.texts.bodyMedium),
          for (final status in PondStatus.values)
            if (ponds.where((p) => p.value.statusAt(now) == status).toList() case final group
                when group.isNotEmpty) ...[
              SectionTitle('${context.l.status(status)} (${group.length})'),
              for (final pond in group) _pondRow(context, pond, now),
            ],
        ],
      );
}

class VisitsScreen extends ConsumerWidget {
  const VisitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final stored = ref.watch(visitsProvider);
    final visits = stored.valueOrNull ?? const [];
    return _OfficerPage(
      title: l.navVisits,
      loading: const PanelsLoading(),
      builder: (ponds, now) {
        final byId = {for (final p in ponds) p.value.pond.id: p.value};
        final planned = [for (final v in visits) if (v.value.status == 'planned') v]
          ..sort((a, b) => a.value.scheduledFor.compareTo(b.value.scheduledFor));
        final groups = [
          (l.visitOverdue, [for (final v in planned) if (_isOverdue(v.value, now)) v]),
          (l.visitPlanned, [for (final v in planned) if (!_isOverdue(v.value, now)) v]),
          (
            l.visitCompleted,
            [for (final v in visits) if (v.value.status != 'planned') v].take(20).toList(),
          ),
        ];
        if (!stored.hasValue) return const [SizedBox(height: 16), PanelsLoading()];
        return [
          if (planned.isEmpty)
            EmptyState(title: l.noVisits, body: l.noVisitsBody, icon: Icons.event_outlined),
          for (final (title, group) in groups)
            if (group.isNotEmpty) ...[
              SectionTitle(title),
              for (final visit in group) VisitPanel(visit, pond: byId[visit.value.pondId], now: now),
            ],
        ];
      },
    );
  }
}

class VisitPanel extends ConsumerWidget {
  const VisitPanel(this.entry, {super.key, required this.pond, required this.now});

  final Entry<FieldVisit> entry;
  final PondSummary? pond;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final visit = entry.value;
    final isPlanned = visit.status == 'planned';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        onTap: () => context.push('/officer/farms/${visit.pondId}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            [?pond?.ownerName, ?pond?.pond.name].join(', '),
            style: context.texts.titleMedium,
          ),
          Text(
            [
              context.dateTime(visit.completedAt ?? visit.scheduledFor),
              if (_isOverdue(visit, now)) l.visitOverdue,
              if (visit.status == 'cancelled') l.visitCancelled,
              ?pond?.pond.village,
            ].join(', '),
            style: context.texts.bodySmall,
          ),
          for (final text in [visit.purpose, visit.observations, visit.recommendations].nonNulls)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(text, style: context.texts.bodyMedium),
            ),
          if (visit.followUpOn != null)
            Text('${l.followUp}: ${context.date(visit.followUpOn!)}', style: context.texts.bodySmall),
          SendState(entry.state),
          if (isPlanned) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                onPressed: () => showFormSheet<void>(context, CompleteVisitForm(visit: visit)),
                child: Text(l.completeVisit),
              ),
              TextButton(
                onPressed: () => ref.read(farmStoreProvider).cancelVisit(visit),
                child: Text(l.cancelVisit),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
