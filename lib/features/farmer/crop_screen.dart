import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/farm_store.dart';
import '../../core/data/parameters.dart';
import '../../core/models/models.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';
import '../pond/pond_forms.dart';
import '../shell/shell.dart';
import 'photo_screen.dart';
import 'today_screen.dart';

final _cropPondProvider = StateProvider.autoDispose<String?>((_) => null);

class CropScreen extends ConsumerWidget {
  const CropScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(context.l.navCrop), actions: const [ShellActions()]),
        body: AsyncList(
          ref.watch(pondsProvider),
          loading: const Padding(padding: pagePadding, child: CropLoading()),
          builder: (ponds) {
            if (ponds.isEmpty) return ListView(padding: pagePadding, children: const [NoPonds(loading: CropLoading())]);
            final chosen = ref.watch(_cropPondProvider);
            final pond =
                ponds.where((p) => p.value.pond.id == chosen).firstOrNull ?? ponds.first;
            return ListView(padding: pagePadding, children: [
              if (ponds.length == 1)
                Text(pond.value.pond.name, style: context.texts.titleLarge)
              else
                PondChips(
                  ponds: ponds,
                  selected: pond.value.pond.id,
                  onSelected: (id) => ref.read(_cropPondProvider.notifier).state = id,
                ),
              const SizedBox(height: 20),
              if (pond.value.hasSimulatedData) const SimulatedNotice(),
              _CropBody(pond.value.pond),
            ]);
          },
        ),
      );
}

class _CropBody extends ConsumerWidget {
  const _CropBody(this.pond);

  final Pond pond;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final crop = ref.watch(pondCropProvider(pond.id));
    if (crop == null) {
      return EmptyState(
        title: l.noCrop,
        icon: Icons.set_meal_outlined,
        action: FilledButton(
          onPressed: () => showFormSheet<void>(
            context,
            StartCropForm(pondId: pond.id, species: pond.species),
          ),
          child: Text(l.startCrop),
        ),
      );
    }
    bool inCrop(DateTime at) => !at.isBefore(crop.stockingDate);
    final feeding = [
      for (final f in ref.watch(pondFeedingProvider(pond.id)).valueOrNull ?? <Entry<FeedingRecord>>[])
        if (inCrop(f.value.recordedAt)) f.value.quantityKg,
    ];
    final deaths = [
      for (final d in ref.watch(pondMortalityProvider(pond.id)).valueOrNull ?? <Entry<MortalityRecord>>[])
        if (inCrop(d.value.recordedAt)) d.value.count,
    ];
    final figures = [
      (
        l.stockCount,
        crop.postLarvaeCount == null ? null : formatCount(crop.postLarvaeCount!),
      ),
      if (feeding.isNotEmpty)
        (l.feedRecorded, '${trim(feeding.fold<double>(0, (a, b) => a + b))} kg'),
      if (deaths.isNotEmpty) (l.deathsRecorded, formatCount(deaths.fold(0, (a, b) => a + b))),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 16),
      Text(l.cropDay(crop.dayOfCulture(now)), style: context.texts.displayMedium),
      const SizedBox(height: 6),
      Text(
        '${Species.of(crop.species).label(l)}. ${l.stockedOn(context.date(crop.stockingDate))}.',
        style: context.texts.bodyLarge,
      ),
      const SizedBox(height: 20),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          for (final (i, (label, value)) in figures.indexed) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(children: [
                Expanded(child: Text(label, style: context.texts.titleMedium)),
                Text(
                  value ?? l.notRecorded,
                  style: value == null ? context.texts.bodyMedium : context.texts.titleLarge,
                ),
              ]),
            ),
          ],
        ]),
      ),
      if (figures.length > 1) ...[
        const SizedBox(height: 8),
        Text(l.last90days, style: context.texts.bodySmall),
      ],
      const SizedBox(height: 20),
      Text(l.growthMissing, style: context.texts.bodyMedium),
      const SizedBox(height: 24),
      OutlinedButton(
        onPressed: () async {
          final sure = await confirm(
            context,
            title: l.finishCropTitle,
            body: l.finishCropBody,
            action: l.finishCrop,
          );
          if (sure) await ref.read(farmStoreProvider).finishCrop(crop);
        },
        child: Text(l.finishCrop),
      ),
    ]);
  }
}
