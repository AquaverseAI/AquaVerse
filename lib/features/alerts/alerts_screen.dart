import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/farm_store.dart';
import '../../core/data/parameters.dart';
import '../../core/models/models.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/providers/providers.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';

class AlertPanel extends ConsumerWidget {
  const AlertPanel(this.entry, {super.key, required this.now, this.showPond = true});

  final Entry<PondAlert> entry;
  final DateTime now;
  final bool showPond;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final alert = entry.value;
    final store = ref.read(farmStoreProvider);
    final (color, tint) = alert.isUrgent
        ? (context.aqua.critical, context.aqua.criticalTint)
        : (context.aqua.watch, context.aqua.watchTint);
    final parameter = Parameter.of(alert.parameter);
    final measured = alert.measuredValue, limit = alert.thresholdValue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        color: alert.acked ? null : tint,
        onTap: showPond ? () => context.push(pondPath(ref, alert.pondId)) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
              alert.acked ? Icons.check_circle_outline : Icons.warning_amber_rounded,
              color: alert.acked ? context.colors.onSurfaceVariant : color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                showPond && alert.pondName != null
                    ? '${alert.pondName}: ${l.alertTitle(alert)}'
                    : l.alertTitle(alert),
                style: context.texts.titleMedium,
              ),
            ),
          ]),
          const SizedBox(height: 6),
          if (parameter != null && measured != null && limit != null)
            Text(
              l.alertMeasured(parameter.format(measured), parameter.format(limit)),
              style: context.texts.bodyMedium,
            )
          else
            Text(alert.message, style: context.texts.bodyMedium),
          Text(context.dateTime(alert.createdAt), style: context.texts.bodySmall),
          if (alert.suppressed)
            Text(
              l.heldBack(alert.suppressionReason ?? l.statusUnknown),
              style: context.texts.bodySmall,
            ),
          SendState(entry.state),
          if (!alert.acked) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: Haptic.success.on(() => store.acknowledgeAlert(alert.id)),
              child: Text(l.acknowledge),
            ),
          ] else if (alert.feedbackUseful == null)
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(l.alertRight, style: context.texts.bodyMedium),
              for (final (label, right) in [(l.yes, true), (l.no, false)])
                TextButton(
                  onPressed: () async {
                    await store.rateAlert(alert.id, wasRight: right);
                    if (context.mounted) showMessage(context, l.thanks, haptic: Haptic.success);
                  },
                  child: Text(label),
                ),
            ]),
        ]),
      ),
    );
  }
}

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(l.alertsTitle)),
      body: PullToUpdate(
        onRefresh: ref.read(syncProvider.notifier).syncNow,
        child: AsyncList(
          ref.watch(alertsProvider),
          loading: const Padding(padding: pagePadding, child: PanelsLoading()),
          builder: (alerts) {
            final open = [for (final a in alerts) if (!a.value.acked) a];
            final seen = [for (final a in alerts) if (a.value.acked) a].take(30).toList();
            return ListView(padding: pagePadding, children: [
              const SyncLine(),
              if (open.isEmpty)
                AfterFirstUpdate(
                  loading: const PanelsLoading(),
                  child: EmptyState(
                    title: l.noAlerts,
                    body: l.noAlertsBody,
                    icon: Icons.notifications_none_rounded,
                  ),
                ),
              for (final alert in open) AlertPanel(alert, now: now),
              if (seen.isNotEmpty) SectionTitle(l.seen),
              for (final alert in seen) AlertPanel(alert, now: now),
            ]);
          },
        ),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notificationsTitle),
        actions: [
          TextButton(onPressed: () => context.push('/alerts'), child: Text(l.alertsTitle)),
        ],
      ),
      body: PullToUpdate(
        onRefresh: ref.read(syncProvider.notifier).syncNow,
        child: AsyncList(
          ref.watch(notificationsProvider),
          loading: const Padding(padding: pagePadding, child: PanelsLoading()),
          builder: (notes) => ListView(padding: pagePadding, children: [
            const SyncLine(),
            if (notes.isEmpty)
              AfterFirstUpdate(
                loading: const PanelsLoading(),
                child: EmptyState(title: l.noNotifications, icon: Icons.notifications_none_rounded),
              ),
            for (final note in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  color: note.value.readAt == null ? context.colors.primaryContainer : null,
                  onTap: () {
                    if (note.value.readAt == null) {
                      ref.read(farmStoreProvider).markNotificationRead(note.id);
                    }
                    final pondId = note.value.pondId;
                    if (pondId != null) context.push(pondPath(ref, pondId));
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(note.value.title, style: context.texts.titleMedium),
                    if (note.value.body.isNotEmpty)
                      Text(note.value.body, style: context.texts.bodyMedium),
                    const SizedBox(height: 4),
                    Text(context.dateTime(note.value.createdAt), style: context.texts.bodySmall),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
