import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/data/farm_store.dart';
import '../../core/models/models.dart';
import '../../core/providers/farm_providers.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/loading.dart';
import '../shell/shell.dart';
import 'today_screen.dart';

/// The pond the next photo is of.
final photoPondProvider = StateProvider<String?>((_) => null);

/// The one thing a farmer sends: a photo of the water. Every value comes from
/// the pond's sensors.
class PhotoScreen extends ConsumerStatefulWidget {
  const PhotoScreen({super.key});

  @override
  ConsumerState<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends ConsumerState<PhotoScreen> {
  File? _photo;
  DateTime? _takenAt;

  /// Only the camera: the server sets a photo beside the readings of the moment
  /// it was taken, which is not known for one from the gallery.
  Future<void> _take() async {
    Haptic.press.play();
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _photo = File(picked.path);
        _takenAt = DateTime.now();
      });
    } on PlatformException {
      if (mounted) showMessage(context, context.l.photoFailed, haptic: Haptic.failure);
    }
  }

  Future<void> _send(String pondId) async {
    await ref.read(farmStoreProvider).addPhoto(pondId: pondId, file: _photo!, takenAt: _takenAt!);
    if (!mounted) return;
    setState(() => _photo = _takenAt = null);
    showSaved(context);
    // The readings and the model's result are there.
    await context.push('/ponds/$pondId');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.photoTitle), actions: const [ShellActions()]),
      body: AsyncList(
        ref.watch(pondsProvider),
        loading: const Padding(padding: pagePadding, child: PhotoPageLoading()),
        builder: (ponds) {
          if (ponds.isEmpty) return ListView(padding: pagePadding, children: const [NoPonds(loading: PhotoPageLoading())]);
          final chosen = ref.watch(photoPondProvider);
          final pond =
              ponds.where((p) => p.value.pond.id == chosen).firstOrNull ??
              (ponds.length == 1 ? ponds.first : null);
          return ListView(
            padding: pagePadding,
            children: [
              if (ponds.length == 1)
                Text(ponds.single.value.pond.name, style: context.texts.titleLarge)
              else ...[
                Text(l.choosePond, style: context.texts.titleLarge),
                const SizedBox(height: 12),
                PondChips(
                  ponds: ponds,
                  selected: pond?.value.pond.id,
                  onSelected: (id) => ref.read(photoPondProvider.notifier).state = id,
                ),
              ],
              const SizedBox(height: 24),
              if (_photo case final photo?) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.file(photo, fit: BoxFit.cover, semanticLabel: l.photoTitle),
                  ),
                ),
                const SizedBox(height: 16),
                if (pond != null)
                  BusyButton(label: l.sendPhoto, onPressed: () => _send(pond.value.pond.id)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _take,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(l.takeAgain),
                ),
              ] else
                FilledButton.icon(
                  onPressed: pond == null ? null : _take,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(l.takePhoto),
                ),
              const SizedBox(height: 20),
              Text(l.photoNote, style: context.texts.bodyMedium),
            ],
          );
        },
      ),
    );
  }
}

class PondChips extends StatelessWidget {
  const PondChips({
    super.key,
    required this.ponds,
    required this.selected,
    required this.onSelected,
  });

  final List<Entry<PondSummary>> ponds;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final pond in ponds)
        ChoiceChip(
          label: Text(pond.value.pond.name),
          selected: pond.value.pond.id == selected,
          onSelected: (_) {
            Haptic.select.play();
            onSelected(pond.value.pond.id);
          },
        ),
    ],
  );
}
