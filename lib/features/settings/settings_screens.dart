import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/assistant/assistant.dart';
import '../../core/assistant/on_device_model.dart';
import '../../core/config/environment_config.dart';
import '../../core/data/farm_store.dart';
import '../../core/database/database.dart';
import '../../core/models/models.dart';
import '../../core/notifications/push.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/providers/providers.dart';
import '../../core/session/session.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widget/pond_widget.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../sign_in/sign_in.dart';

final _notificationsAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(localNotificationsProvider).isAllowed(),
);

final _batteryLimitedProvider = FutureProvider.autoDispose<bool?>(
  (ref) => ref.watch(batteryLimitsProvider).areOn(),
);

final _canAddWidgetProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(pondWidgetProvider).canAdd(),
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final user = ref.watch(sessionProvider).user;
    final int legacyLeft = ref.watch(legacyEntriesLeftProvider);
    final waiting = (ref.watch(outboxProvider).valueOrNull ?? const []).length +
        (ref.watch(photosProvider).valueOrNull ?? const []).length;
    final theme = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(user?.name ?? l.profileTitle),
          subtitle: Text([?user?.phone, ?user?.village, ?user?.district].join(', ')),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => showFormSheet<void>(
            context,
            Builder(builder: (sheet) => ProfileForm(onSaved: () => Navigator.pop(sheet))),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.translate),
          title: Text(l.language),
          subtitle: Text(languageNames[ref.watch(languageProvider)]!),
          onTap: () => showFormSheet<void>(context, const LanguagePicker()),
        ),
        ListTile(
          leading: const Icon(Icons.schedule_send_outlined),
          title: Text(l.unsentTitle),
          subtitle: Text([
            if (waiting > 0) l.waitingCount(waiting),
            if (legacyLeft > 0) l.legacyCount(legacyLeft),
            if (waiting + legacyLeft == 0) l.unsentEmpty,
          ].join('\n')),
          onTap: () => context.push('/unsent'),
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(l.helpTitle),
          onTap: () => context.push('/help'),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(l.appearance, style: context.texts.titleMedium),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (mode, label) in [
              (ThemeMode.system, l.themeSystem),
              (ThemeMode.light, l.themeLight),
              (ThemeMode.dark, l.themeDark),
            ])
              ChoiceChip(
                label: Text(label),
                selected: mode == theme,
                onSelected: (_) {
                  Haptic.select.play();
                  ref.read(themeModeProvider.notifier).set(mode);
                },
              ),
          ]),
        ),
        const SizedBox(height: 16),
        const Divider(),
        const _NotificationSetting(),
        const _BatterySetting(),
        const _WidgetSetting(),
        if (EnvironmentConfig.usesOnDeviceAi) const _ModelSetting(),
        const Divider(),
        ListTile(
          leading: Icon(Icons.logout, color: context.aqua.critical),
          title: Text(l.signOut, style: TextStyle(color: context.aqua.critical)),
          onTap: () async {
            final sure = await confirm(
              context,
              title: l.signOutTitle,
              body: [l.signOutBody, if (waiting > 0) l.signOutUnsent(waiting)].join('\n\n'),
              action: l.signOut,
            );
            if (sure) await ref.read(signOutProvider)();
          },
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            [
              l.version(EnvironmentConfig.appVersion),
              if (!EnvironmentConfig.isProduction) EnvironmentConfig.current.name,
            ].join(', '),
            style: context.texts.bodySmall,
          ),
        ),
      ]),
    );
  }
}

class _NotificationSetting extends ConsumerWidget {
  const _NotificationSetting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final allowed = ref.watch(_notificationsAllowedProvider).valueOrNull;
    return ListTile(
      leading: const Icon(Icons.notifications_none_rounded),
      title: Text(l.notificationsTitle),
      subtitle: allowed == null
          ? null
          : Text(
              !allowed
                  ? l.pushDenied
                  : ref.read(pushProvider).isAvailable
                      ? l.pushOn
                      : l.pushChecked,
            ),
      trailing: allowed == false
          ? TextButton(
              onPressed: () async {
                await ref.read(localNotificationsProvider).askPermission();
                ref.invalidate(_notificationsAllowedProvider);
              },
              child: Text(l.allowNotifications),
            )
          : null,
    );
  }
}

/// Shown only while the phone may hold back the background check.
class _BatterySetting extends ConsumerStatefulWidget {
  const _BatterySetting();

  @override
  ConsumerState<_BatterySetting> createState() => _BatterySettingState();
}

class _BatterySettingState extends ConsumerState<_BatterySetting> {
  // The person comes back from the phone's settings.
  late final _lifecycle = AppLifecycleListener(onResume: () => ref.invalidate(_batteryLimitedProvider));

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(_batteryLimitedProvider).valueOrNull != true) return const SizedBox.shrink();
    return ListTile(
      leading: Icon(Icons.battery_alert_outlined, color: context.aqua.watch),
      title: Text(context.l.batteryTitle),
      subtitle: Text(context.l.batteryBody),
      onTap: () => ref.read(batteryLimitsProvider).openSettings(),
    );
  }
}

class _WidgetSetting extends ConsumerWidget {
  const _WidgetSetting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(_canAddWidgetProvider).valueOrNull != true) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.widgets_outlined),
      title: Text(context.l.widgetAdd),
      subtitle: Text(context.l.widgetAddBody),
      onTap: () => ref.read(pondWidgetProvider).add(),
    );
  }
}

class _ModelSetting extends ConsumerWidget {
  const _ModelSetting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final status = ref.watch(onDeviceModelStatusProvider).valueOrNull;
    return ListTile(
      leading: const Icon(Icons.memory_outlined),
      title: Text(l.onDeviceAi),
      subtitle: switch (status) {
        null => null,
        OnDeviceModelStatus.available => Text(l.aiAvailable),
        OnDeviceModelStatus.downloadable => Text(l.aiDownloadable),
        OnDeviceModelStatus.downloading => Text(l.aiDownloading),
        OnDeviceModelStatus.unavailable => Text(l.aiUnavailable),
      },
      trailing: status == OnDeviceModelStatus.downloadable
          ? TextButton(
              onPressed: () async {
                showMessage(context, l.aiDownloading);
                try {
                  await ref.read(onDeviceModelProvider).download();
                } on PlatformException {
                  if (context.mounted) showMessage(context, l.updateFailed);
                }
                if (context.mounted) ref.invalidate(onDeviceModelStatusProvider);
              },
              child: Text(l.download),
            )
          : null,
    );
  }
}

/// Entries the server does not have, and the ones it refused.
class UnsentScreen extends ConsumerWidget {
  const UnsentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final items = ref.watch(outboxProvider).valueOrNull ?? const [];
    final photos = ref.watch(photosProvider).valueOrNull ?? const [];
    final legacyLeft = ref.watch(legacyEntriesLeftProvider);
    final ponds = {
      for (final p in ref.watch(pondsProvider).valueOrNull ?? <Entry<PondSummary>>[])
        p.value.pond.id: p.value.pond.name,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.unsentTitle)),
      body: ListView(padding: pagePadding, children: [
        const SyncLine(opensUnsent: false),
        if (legacyLeft > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(child: Text(l.legacyLeft(legacyLeft))),
          ),
        if (items.isNotEmpty || photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(
              onPressed: ref.watch(syncProvider.select((s) => s.running))
                  ? null
                  : ref.read(syncProvider.notifier).syncNow,
              icon: const Icon(Icons.sync),
              label: Text(l.retry),
            ),
          )
        else if (legacyLeft == 0)
          EmptyState(title: l.unsentEmpty, icon: Icons.cloud_done_outlined),
        for (final item in items)
          _UnsentPanel(
            title: switch (item.kind) {
              RecordKind.log => l.kindLog,
              RecordKind.feeding => l.kindFeeding,
              RecordKind.mortality => l.kindMortality,
              RecordKind.pond => l.kindPond,
              RecordKind.crop => l.kindCrop,
              RecordKind.visit => l.kindVisit,
              RecordKind.intervention => l.kindTask,
              RecordKind.alert => l.alertsTitle,
              RecordKind.notification => l.notificationsTitle,
              RecordKind.advisory => l.adviceTitle,
            },
            pond: ponds[item.pondId],
            at: item.createdAt,
            isRefused: item.rejected,
            reason: item.lastError,
            onRetry: () => ref.read(farmStoreProvider).retry(item),
            onDiscard: () => ref.read(farmStoreProvider).discard(item),
          ),
        for (final photo in photos)
          _UnsentPanel(
            title: l.kindPhoto,
            pond: ponds[photo.pondId],
            at: photo.createdAt,
            isRefused: photo.rejected,
            reason: photo.lastError,
            onRetry: () async {
              await ref.read(databaseProvider).updatePhoto(
                    photo.id,
                    const PhotoUploadsCompanion(
                      rejected: Value(false),
                      nextAttemptAt: Value(null),
                      lastError: Value(null),
                    ),
                  );
              await ref.read(syncProvider.notifier).syncNow();
            },
            onDiscard: () => ref.read(farmStoreProvider).discardPhoto(photo),
          ),
      ]),
    );
  }
}

class _UnsentPanel extends StatelessWidget {
  const _UnsentPanel({
    required this.title,
    required this.pond,
    required this.at,
    required this.isRefused,
    required this.reason,
    required this.onRetry,
    required this.onDiscard,
  });

  final String title;
  final String? pond;
  final DateTime at;
  final bool isRefused;
  final String? reason;
  final Future<void> Function() onRetry;
  final Future<void> Function() onDiscard;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        color: isRefused ? context.aqua.criticalTint : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: context.texts.titleMedium),
          Text([?pond, context.dateTime(at)].join(', '), style: context.texts.bodySmall),
          const SizedBox(height: 4),
          SendState(isRefused ? SyncState.rejected : SyncState.pending),
          if (isRefused) ...[
            if (reason != null) Text(reason!, style: context.texts.bodyMedium),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              OutlinedButton(onPressed: onRetry, child: Text(l.sendAgain)),
              TextButton(
                onPressed: () async {
                  final sure = await confirm(
                    context,
                    title: l.discardTitle,
                    body: l.discardBody,
                    action: l.discard,
                  );
                  if (sure) await onDiscard();
                },
                child: Text(l.discard),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// The guide the offline assistant answers from, readable without asking.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    const order = [
      GuideTopic.oxygen,
      GuideTopic.deaths,
      GuideTopic.ammonia,
      GuideTopic.feed,
      GuideTopic.water,
      GuideTopic.harvest,
      GuideTopic.treatment,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.helpTitle)),
      body: ListView(padding: pagePadding, children: [
        Text(l.helpNote, style: context.texts.bodyMedium),
        const SizedBox(height: 12),
        for (final topic in order)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: Text(topic.title(l), style: context.texts.titleMedium),
            children: [
              Text(topic.body(l), style: context.texts.bodyLarge),
              const SizedBox(height: 10),
              ListenButton(topic.body(l)),
            ],
          ),
      ]),
    );
  }
}
