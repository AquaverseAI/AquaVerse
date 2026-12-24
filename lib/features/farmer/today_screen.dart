import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/session/session.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';
import '../../shared/widgets/pond_row.dart';
import '../officer/visit_forms.dart';
import '../pond/pond_forms.dart';
import '../pond/pond_screen.dart';
import '../shell/shell.dart';
import 'photo_screen.dart';

/// The pond that needs the farmer most, then what the officer asked for, then
/// the rest.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final name = ref.watch(sessionProvider.select((s) => s.user?.name)) ?? '';
    final tasks = (ref.watch(interventionsProvider).valueOrNull ?? const [])
        .where((t) => t.value.status == 'open')
        .toList();
    final advice = (ref.watch(advisoriesProvider).valueOrNull ?? const [])
        .where((a) => a.value.expiresAt?.isAfter(now) ?? true)
        .take(3)
        .toList();
    final openAlerts = (ref.watch(alertsProvider).valueOrNull ?? const [])
        .where((a) => !a.value.acked)
        .length;
    return Scaffold(
      appBar: AppBar(title: Text(l.greeting(name)), actions: const [ShellActions()]),
      body: PullToUpdate(
        onRefresh: ref.read(syncProvider.notifier).syncNow,
        child: ListView(padding: pagePadding, children: [
          const SyncLine(),
          AsyncList(
            ref.watch(sortedPondsProvider),
            loading: const PondLoading(),
            builder: (ponds) {
              if (ponds.isEmpty) return const NoPonds();
              final names = {for (final p in ponds) p.value.pond.id: p.value.pond.name};
              final first = ponds.first;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (ponds.any((p) => p.value.hasSimulatedData)) const SimulatedNotice(),
                const SizedBox(height: 16),
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => context.push('/ponds/${first.value.pond.id}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(first.value.pond.name, style: context.texts.headlineMedium),
                      const SizedBox(height: 10),
                      PondHeadline(entry: first, now: now),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  FilledButton.icon(
                    onPressed: () {
                      ref.read(photoPondProvider.notifier).state = first.value.pond.id;
                      context.go('/photo');
                    },
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(l.checkPond),
                  ),
                  if (openAlerts > 0)
                    OutlinedButton.icon(
                      onPressed: () => context.push('/alerts'),
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: Text(l.openAlerts(openAlerts)),
                    ),
                ]),
                if (tasks.isNotEmpty) SectionTitle(l.tasksTitle),
                for (final task in tasks)
                  TaskPanel(task, canResolve: true, pondName: names[task.value.pondId]),
                if (ponds.length > 1) SectionTitle(l.otherPonds),
                for (final pond in ponds.skip(1))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: PondRow(
                      entry: pond,
                      now: now,
                      onTap: () => context.push('/ponds/${pond.value.pond.id}'),
                    ),
                  ),
              ]);
            },
          ),
          if (advice.isNotEmpty) SectionTitle(l.adviceTitle),
          for (final item in advice) AdvicePanel(item.value),
        ]),
      ),
    );
  }
}

class AdvicePanel extends StatelessWidget {
  const AdvicePanel(this.advice, {super.key});

  final Advisory advice;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(advice.title, style: context.texts.titleMedium),
            const SizedBox(height: 4),
            Text(advice.body, style: context.texts.bodyLarge),
            const SizedBox(height: 4),
            Text(context.date(advice.issuedAt), style: context.texts.bodySmall),
            const SizedBox(height: 10),
            ListenButton('${advice.title}. ${advice.body}'),
          ]),
        ),
      );
}

class NoPonds extends StatelessWidget {
  const NoPonds({super.key, this.loading = const PondLoading()});

  final Widget loading;

  @override
  Widget build(BuildContext context) => AfterFirstUpdate(
        loading: loading,
        child: EmptyState(
          title: context.l.noPonds,
          body: context.l.noPondsBody,
          icon: Icons.water_outlined,
          action: FilledButton.icon(
            onPressed: () => showFormSheet<String>(context, const NewPondForm()),
            icon: const Icon(Icons.add),
            label: Text(context.l.addPond),
          ),
        ),
      );
}

/// The farmer's pond. A farmer has one; more can only come from records made
/// before that rule, and those are listed so that none is hidden.
class PondsScreen extends ConsumerWidget {
  const PondsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final own = ref.watch(sortedPondsProvider).valueOrNull ?? const [];
    if (own.length == 1) {
      final id = own.single.value.pond.id;
      return PondScreen(key: ValueKey(id), pondId: id, isTab: true);
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.navPonds), actions: const [ShellActions()]),
      body: PullToUpdate(
        onRefresh: ref.read(syncProvider.notifier).syncNow,
        child: ListView(padding: pagePadding, children: [
          const SyncLine(),
          AsyncList(
            ref.watch(sortedPondsProvider),
            loading: const PondLoading(),
            builder: (ponds) => ponds.isEmpty
                ? const NoPonds()
                : Column(children: [
                    if (ponds.any((p) => p.value.hasSimulatedData)) const SimulatedNotice(),
                    const SizedBox(height: 12),
                    for (final pond in ponds)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PondRow(
                          entry: pond,
                          now: now,
                          onTap: () => context.push('/ponds/${pond.value.pond.id}'),
                        ),
                      ),
                  ]),
          ),
        ]),
      ),
    );
  }
}
