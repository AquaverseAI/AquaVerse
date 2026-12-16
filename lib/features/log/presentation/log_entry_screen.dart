import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/repositories/log_repository.dart';
import '../../../core/repositories/media_repository.dart';
import '../../../core/sync/outbox_processor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/bottom_nav_bar.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/speaker_button.dart';

// ── State ─────────────────────────────────────────────────────────────────────
class LogEntryFormState {
  final List<String> photos; // server media IDs or offline local references
  final List<String> localPhotoPaths; // local file paths for preview
  final bool isUploading;
  final bool isSubmitting;
  final bool isSuccess;
  final String? errorMessage;
  final String? aiAnalysisNote;

  const LogEntryFormState({
    this.photos = const [],
    this.localPhotoPaths = const [],
    this.isUploading = false,
    this.isSubmitting = false,
    this.isSuccess = false,
    this.errorMessage,
    this.aiAnalysisNote,
  });

  LogEntryFormState copyWith({
    List<String>? photos,
    List<String>? localPhotoPaths,
    bool? isUploading,
    bool? isSubmitting,
    bool? isSuccess,
    String? errorMessage,
    String? aiAnalysisNote,
  }) {
    return LogEntryFormState(
      photos: photos ?? this.photos,
      localPhotoPaths: localPhotoPaths ?? this.localPhotoPaths,
      isUploading: isUploading ?? this.isUploading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isSuccess: isSuccess ?? this.isSuccess,
      errorMessage: errorMessage,
      aiAnalysisNote: aiAnalysisNote ?? this.aiAnalysisNote,
    );
  }
}

class LogEntryController extends StateNotifier<LogEntryFormState> {
  final Ref ref;

  LogEntryController(this.ref) : super(const LogEntryFormState());
  final Map<String, XFile> _selectedFiles = {};

  /// Captures photo via camera or picks from gallery and uploads via MediaRepository.
  Future<void> pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    XFile? pickedFile;

    try {
      pickedFile = await picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
        maxHeight: 1280,
      );
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Unable to access camera or gallery: $e',
      );
      return;
    }

    if (pickedFile == null) return; // User cancelled

    final id = 'local_${const Uuid().v4()}';
    _selectedFiles[id] = pickedFile;
    state = state.copyWith(
      photos: [...state.photos, id],
      localPhotoPaths: [...state.localPhotoPaths, pickedFile.path],
      isUploading: false,
    );
  }

  void removePhoto(int index) {
    _selectedFiles.remove(state.photos[index]);
    final updatedMediaIds = List<String>.from(state.photos)..removeAt(index);
    final updatedPaths = List<String>.from(state.localPhotoPaths)
      ..removeAt(index);
    state = state.copyWith(
      photos: updatedMediaIds,
      localPhotoPaths: updatedPaths,
      aiAnalysisNote: updatedMediaIds.isEmpty ? null : state.aiAnalysisNote,
    );
  }

  Future<void> submitPondCheck(String pondId) async {
    if (state.isSubmitting || state.isUploading) return;
    if (pondId.isEmpty) {
      state = state.copyWith(errorMessage: 'Select a verified pond first.');
      return;
    }
    if (state.photos.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Please capture or select at least one pond photo.',
      );
      return;
    }

    state = state.copyWith(isSubmitting: true, errorMessage: null);

    try {
      final clientLogId = const Uuid().v4();
      final now = DateTime.now();

      final log = PondLog(
        id: clientLogId,
        clientLogId: clientLogId,
        pondId: pondId,
        loggedAt: now,
        photoUrls: state.photos,
        syncStatus: SyncStatus.pending,
        notes: 'Pond visual check with ${state.photos.length} photo(s)',
      );

      // 1. Save to Drift local logs & outbox tables
      final media = ref.read(mediaRepositoryProvider);
      final selected = List<String>.from(state.photos);
      await ref
          .read(logRepositoryProvider)
          .addLog(
            log,
            queueAttachments: () async {
              for (final id in selected) {
                final file = _selectedFiles[id];
                if (file == null) {
                  throw StateError('Selected photo unavailable');
                }
                await media.queuePhoto(
                  file: file,
                  pondId: pondId,
                  clientLogId: clientLogId,
                  id: id,
                );
              }
            },
          );

      // 2. Trigger background outbox sync
      Future.microtask(() => ref.read(outboxProcessorProvider).syncOutbox());

      // 3. Refresh log provider
      ref.invalidate(pondLogsProvider);

      state = state.copyWith(isSubmitting: false, isSuccess: true);
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Failed to save pond check: $e',
      );
    }
  }

  void reset() {
    _selectedFiles.clear();
    state = const LogEntryFormState();
  }
}

final logEntryControllerProvider =
    StateNotifierProvider<LogEntryController, LogEntryFormState>((ref) {
      return LogEntryController(ref);
    });

// ── UI Screen ─────────────────────────────────────────────────────────────────
class LogEntryScreen extends ConsumerStatefulWidget {
  const LogEntryScreen({super.key});

  @override
  ConsumerState<LogEntryScreen> createState() => _LogEntryScreenState();
}

class _LogEntryScreenState extends ConsumerState<LogEntryScreen> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(logEntryControllerProvider);
    final ctrl = ref.read(logEntryControllerProvider.notifier);
    final currentLang = ref.watch(appLanguageProvider);
    final pondId = ref.watch(currentPondIdProvider);

    final isTamil = currentLang == 'ta';

    if (state.isSuccess) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          title: Text(
            isTamil ? 'பதிவு சேமிக்கப்பட்டது' : 'Pond Check Saved',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: _buildSuccessView(context, isTamil),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: BackButton(
          color: AppColors.textPrimary,
          onPressed: () => context.go('/today'),
        ),
        title: Text(
          isTamil ? 'குளத்துப் பரிசோதனை — $pondId' : 'Log Pond Check — $pondId',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          SpeakerButton(
            textToSpeak: isTamil
                ? 'குளத்துப் பரிசோதனைக்காக நீரின் மேற்பரப்பை புகைப்படம் எடுக்கவும்.'
                : 'Take a photo of the pond water surface to complete your pond check.',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status speed banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.swatchCyanTeal.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.swatchCyanTeal.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.camera_alt_rounded,
                    size: 20,
                    color: AppColors.swatchTealDeep,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isTamil
                          ? 'புகைப்படப் பரிசோதனை • உடனடி AI பகுப்பாய்வு • ஆஃப்லைனில் செயல்படும்'
                          : 'Photo Pond Check • Instant AI Analysis • Works 100% Offline',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.swatchTealDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ── PRIMARY PHOTO CAPTURE HERO CARD ────────────────────────────
            _buildPrimaryCameraCard(context, isTamil, state, ctrl),
            const SizedBox(height: 18),

            // ── PHOTO PREVIEWS ──────────────────────────────────────────────
            if (state.localPhotoPaths.isNotEmpty) ...[
              _buildPhotoPreviewList(context, isTamil, state, ctrl),
              const SizedBox(height: 18),
            ],

            // ── AI VISION INSPECTION CARD ───────────────────────────────────
            _buildAiAnalysisCard(isTamil, state),
            const SizedBox(height: 24),

            // Error display
            if (state.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.critical.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.critical.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: AppColors.critical,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.errorMessage!,
                        style: const TextStyle(
                          color: AppColors.critical,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Primary Submit Button
            PrimaryButton(
              label: isTamil
                  ? 'குளத்துப் பரிசோதனையைச் சேமி'
                  : 'Save Pond Check',
              icon: Icons.check_circle_rounded,
              isLoading: state.isSubmitting,
              onPressed: (state.isSubmitting || state.isUploading)
                  ? null
                  : () => ctrl.submitPondCheck(pondId),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
      bottomNavigationBar: FarmerBottomNavBar(
        currentIndex: 1,
        onTap: (i) {
          switch (i) {
            case 0:
              context.go('/today');
              break;
            case 1:
              break;
            case 2:
              context.go('/ask');
              break;
            case 3:
              context.go('/alerts');
              break;
            case 4:
              context.go('/crop');
              break;
          }
        },
      ),
    );
  }

  /// Primary Hero Camera Card — Big tactile photo applying option
  Widget _buildPrimaryCameraCard(
    BuildContext context,
    bool isTamil,
    LogEntryFormState state,
    LogEntryController ctrl,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 8),
          // Large Camera Button with animated glow
          InkWell(
            onTap: state.isUploading
                ? null
                : () => ctrl.pickPhoto(ImageSource.camera),
            borderRadius: BorderRadius.circular(44),
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [
                    AppColors.swatchCyanBright,
                    AppColors.swatchTealDeep,
                    AppColors.swatchTealDark,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.swatchCyanBright.withValues(alpha: 0.35),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Center(
                child: state.isUploading
                    ? const SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      )
                    : const Icon(
                        Icons.camera_alt_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            isTamil ? 'குளத்துப் படம் எடுக்கவும்' : 'Take Pond Photo',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              isTamil
                  ? 'நீரின் மேற்பரப்பு, நிறம் மற்றும் பாசித் தோற்றம் தெளிவாகத் தெரியுமாறு படம் எடுக்கவும்.'
                  : 'Capture clear sunlight overhead view of water surface, color, and phytoplankton bloom.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Secondary Gallery Option
          TextButton.icon(
            onPressed: state.isUploading
                ? null
                : () => ctrl.pickPhoto(ImageSource.gallery),
            icon: const Icon(
              Icons.photo_library_rounded,
              size: 18,
              color: AppColors.swatchTealDark,
            ),
            label: Text(
              isTamil
                  ? 'அல்லது கேலரியில் இருந்து தேர்வு செய்யவும்'
                  : 'Or select from gallery',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.swatchTealDark,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  /// Photo Preview List with media status indicator
  Widget _buildPhotoPreviewList(
    BuildContext context,
    bool isTamil,
    LogEntryFormState state,
    LogEntryController ctrl,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isTamil
                  ? 'தேர்ந்தெடுக்கப்பட்ட படங்கள் (${state.localPhotoPaths.length})'
                  : 'Captured Photos (${state.localPhotoPaths.length})',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            if (state.isUploading)
              Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.swatchTealDeep,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isTamil ? 'பதிவேற்றப்படுகிறது...' : 'Uploading...',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.swatchTealDeep,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: state.localPhotoPaths.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final path = state.localPhotoPaths[i];
              final mediaId = i < state.photos.length ? state.photos[i] : null;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.swatchCyanTeal.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _buildPhotoWidget(path),
                  ),
                  // Media Status Pill
                  if (mediaId != null)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          mediaId.startsWith('local_')
                              ? 'Selected'
                              : 'Cloud Committed',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  // Remove button
                  Positioned(
                    top: -6,
                    right: -6,
                    child: GestureDetector(
                      onTap: () => ctrl.removePhoto(i),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.critical,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoWidget(String path) {
    if (kIsWeb) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          color: AppColors.swatchCyanTeal.withValues(alpha: 0.1),
          child: const Center(
            child: Icon(
              Icons.image_rounded,
              color: AppColors.swatchTealDeep,
              size: 36,
            ),
          ),
        ),
      );
    }

    try {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.swatchCyanTeal.withValues(alpha: 0.1),
            child: const Center(
              child: Icon(
                Icons.image_rounded,
                color: AppColors.swatchTealDeep,
                size: 36,
              ),
            ),
          ),
        );
      }
    } catch (_) {}

    return Container(
      color: AppColors.swatchCyanTeal.withValues(alpha: 0.1),
      child: const Center(
        child: Icon(
          Icons.image_rounded,
          color: AppColors.swatchTealDeep,
          size: 36,
        ),
      ),
    );
  }

  /// AI Water Quality Analysis Status Card
  Widget _buildAiAnalysisCard(bool isTamil, LogEntryFormState state) {
    return AppCard(
      child: Text(
        isTamil
            ? 'படப் பகுப்பாய்வு தற்போது கிடைக்கவில்லை.'
            : 'Photo analysis is not available. Photos are saved for review; no water quality diagnosis has been made.',
      ),
    );
  }

  Widget _buildSuccessView(BuildContext context, bool isTamil) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.seaGreen.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                size: 68,
                color: AppColors.seaGreen,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              isTamil
                  ? 'குளத்துப் பரிசோதனை பதிவு செய்யப்பட்டது!'
                  : 'Pond Check Recorded!',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              isTamil
                  ? 'உங்கள் புகைப்படப் பதிவு SQLite சேமிப்பகத்தில் பாதுகாப்பாக உள்ளது. இணைய இணைப்பு உள்ளபோது மேகக்கணியில் ஒத்திசைக்கப்படும்.'
                  : 'Your photo check is saved locally to SQLite. Media and telemetry will sync with cloud storage automatically.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            PrimaryButton(
              label: isTamil
                  ? 'இன்றைய பக்கத்திற்குத் திரும்பு'
                  : 'Back to Today Dashboard',
              onPressed: () {
                ref.read(logEntryControllerProvider.notifier).reset();
                context.go('/today');
              },
            ),
          ],
        ),
      ),
    );
  }
}
