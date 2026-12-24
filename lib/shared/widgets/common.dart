import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/database.dart';
import '../../core/models/models.dart';
import '../../core/network/api_failure.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/session/session.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/voice/speech.dart';
import '../format.dart';
import '../haptics.dart';

const pagePadding = EdgeInsets.fromLTRB(16, 8, 16, 32);

/// A pond's page inside the signed-in person's own workspace.
String pondPath(WidgetRef ref, String pondId) =>
    ref.read(sessionProvider).role == UserRole.officer
        ? '/officer/farms/$pondId'
        : '/ponds/$pondId';

void showMessage(BuildContext context, String text, {Haptic? haptic}) {
  haptic?.play();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// It is on the phone; the entry itself shows whether the server has it.
void showSaved(BuildContext context) =>
    showMessage(context, context.l.savedOnPhone, haptic: Haptic.success);

/// White surface for things that belong together.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.color, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: Haptic.select.on(onTap),
          child: Padding(padding: padding ?? const EdgeInsets.all(16), child: child),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 28, 0, 10),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: context.texts.titleLarge))),
          ?trailing,
        ]),
      );
}

/// Status in words and shape, never by colour alone.
class StatusLabel extends StatelessWidget {
  const StatusLabel(this.status, {super.key});

  final PondStatus status;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.aqua.tintOf(status),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              switch (status) {
                PondStatus.critical => Icons.priority_high_rounded,
                PondStatus.watch => Icons.visibility_outlined,
                PondStatus.unknown => Icons.question_mark_rounded,
                PondStatus.good => Icons.check_rounded,
              },
              size: 16,
              color: context.aqua.ofStatus(status),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                context.l.status(status),
                style: context.texts.labelMedium!.copyWith(color: context.aqua.ofStatus(status)),
              ),
            ),
          ]),
        ),
      );
}

/// Marks an entry the server does not have. Nothing is shown once it does.
class SendState extends StatelessWidget {
  const SendState(this.state, {super.key});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    if (state == SyncState.synced) return const SizedBox.shrink();
    final isRefused = state == SyncState.rejected;
    final color = isRefused ? context.aqua.critical : context.aqua.unknown;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(isRefused ? Icons.error_outline : Icons.schedule_send_outlined, size: 16, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          isRefused ? context.l.refused : context.l.waiting,
          style: context.texts.labelSmall!.copyWith(color: color),
        ),
      ),
    ]);
  }
}

/// How current the screen is, and what has not been sent.
class SyncLine extends ConsumerWidget {
  const SyncLine({super.key, this.opensUnsent = true});

  final bool opensUnsent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final status = ref.watch(syncProvider);
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final queue = ref.watch(outboxProvider).valueOrNull ?? const [];
    final photos = ref.watch(photosProvider).valueOrNull ?? const [];
    final refused = queue.where((i) => i.rejected).length + photos.where((p) => p.rejected).length;
    final waiting = queue.length + photos.length - refused;
    final last = status.lastSyncAt;

    final (icon, text) = switch (status) {
      SyncStatus(running: true) when last == null => (Icons.sync, l.updating),
      SyncStatus(isOffline: true) => (
          Icons.cloud_off_outlined,
          last == null ? l.offlineNever : l.offlineSince(l.ago(last, now)),
        ),
      SyncStatus(failure: ApiFailure()) => (Icons.sync_problem_outlined, l.updateFailed),
      _ when last != null => (Icons.cloud_done_outlined, l.updatedAt(l.ago(last, now))),
      _ => (Icons.sync, l.updating),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: opensUnsent && waiting + refused > 0
          ? () => context.push('/unsent')
          : Haptic.press.on(() => ref.read(syncProvider.notifier).syncNow()),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(text: text, children: [
                if (waiting > 0) TextSpan(text: '  ${l.waitingCount(waiting)}'),
                if (refused > 0)
                  TextSpan(
                    text: '  ${l.refusedCount(refused)}',
                    style: TextStyle(color: context.aqua.critical, fontWeight: FontWeight.w600),
                  ),
              ]),
              style: context.texts.bodySmall,
            ),
          ),
          if (opensUnsent && waiting + refused > 0)
            Icon(Icons.chevron_right, size: 20, color: context.colors.onSurfaceVariant),
        ]),
      ),
    );
  }
}

/// Demo ponds must never be taken for real ones.
class SimulatedNotice extends StatelessWidget {
  const SimulatedNotice({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: context.aqua.watchTint,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(children: [
          Icon(Icons.science_outlined, size: 18, color: context.aqua.watch),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.l.simulatedBanner,
              style: context.texts.labelMedium!.copyWith(color: context.aqua.watch),
            ),
          ),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.body, this.action, this.icon});

  final String title;
  final String? body;
  final Widget? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) ...[
            Icon(icon, size: 40, color: context.colors.primary),
            const SizedBox(height: 16),
          ],
          Text(title, style: context.texts.headlineSmall),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(body!, style: context.texts.bodyLarge),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      );
}

/// Shows [child] once the server has answered: before that, an empty phone does
/// not mean an empty farm.
class AfterFirstUpdate extends ConsumerWidget {
  const AfterFirstUpdate({super.key, required this.loading, required this.child});

  final Widget loading;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncProvider);
    if (status.lastSyncAt != null) return child;
    if (status.failure == null || status.running) {
      return loading;
    }
    return EmptyState(
      title: status.isOffline ? context.l.offlineNever : context.l.updateFailed,
      icon: Icons.cloud_off_outlined,
      action: FilledButton(
        onPressed: ref.read(syncProvider.notifier).syncNow,
        child: Text(context.l.retry),
      ),
    );
  }
}

class AsyncList<T> extends StatelessWidget {
  const AsyncList(this.value, {super.key, required this.loading, required this.builder});

  final AsyncValue<T> value;

  /// In the shape of what [builder] makes.
  final Widget loading;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => value.when(
        skipLoadingOnReload: true,
        data: builder,
        loading: () => loading,
        error: (_, _) => EmptyState(title: context.l.failServer, icon: Icons.error_outline),
      );
}

/// Reads [text] aloud, in the app's language unless [language] says otherwise.
class ListenButton extends ConsumerWidget {
  const ListenButton(this.text, {super.key, this.language});

  final String text;
  final String? language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isReading = ref.watch(speechOutputProvider) == text;
    return OutlinedButton.icon(
      onPressed: () async {
        Haptic.press.play();
        final speech = ref.read(speechOutputProvider.notifier);
        if (isReading) return speech.stop();
        final spoke = await speech.speak(text, language ?? ref.read(languageProvider));
        if (!spoke && context.mounted) showMessage(context, context.l.ttsUnavailable, haptic: Haptic.failure);
      },
      icon: Icon(isReading ? Icons.stop_rounded : Icons.volume_up_outlined),
      label: Text(isReading ? context.l.stopListening : context.l.listen),
    );
  }
}

/// A button that cannot be pressed twice while its work is running.
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final Future<void> Function()? onPressed;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  /// Saving on the phone takes a moment too short to be worth a sign.
  bool _isSlow = false;
  Timer? _slow;

  Future<void> _run() async {
    Haptic.press.play();
    setState(() => _busy = true);
    _slow = Timer(const Duration(milliseconds: 250), () => setState(() => _isSlow = true));
    try {
      await widget.onPressed!();
    } finally {
      _slow?.cancel();
      if (mounted) setState(() => _busy = _isSlow = false);
    }
  }

  @override
  void dispose() {
    _slow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _busy || widget.onPressed == null ? null : _run,
          icon: _isSlow
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : widget.icon == null
                  ? null
                  : Icon(widget.icon),
          label: Text(widget.label, textAlign: TextAlign.center),
        ),
      );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l.cancel)),
          TextButton(
            onPressed: Haptic.press.on(() => Navigator.pop(context, true)),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// A form in a sheet that stays above the keyboard.
Future<T?> showFormSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: child,
      ),
    );

/// Pulling down asks the server again.
class PullToUpdate extends StatelessWidget {
  const PullToUpdate({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () {
          Haptic.press.play();
          return onRefresh();
        },
        child: child,
      );
}
