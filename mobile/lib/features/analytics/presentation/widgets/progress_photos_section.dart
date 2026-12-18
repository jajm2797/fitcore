import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/entities/analytics_entities.dart';
import '../../domain/services/progress_photo_local_store.dart';

/// Private on-device progress photos gallery and side-by-side Before / After viewer.
class ProgressPhotosSection extends StatefulWidget {
  const ProgressPhotosSection({
    super.key,
    required this.photos,
    required this.localStore,
    required this.onPhotoCaptured,
    required this.onPhotoDeleted,
    this.currentWeightKg,
  });

  final List<ProgressPhoto> photos;
  final ProgressPhotoLocalStore? localStore;
  final void Function(String fileName, ProgressPhotoCategory category)
      onPhotoCaptured;
  final ValueChanged<String> onPhotoDeleted;
  final double? currentWeightKg;

  @override
  State<ProgressPhotosSection> createState() => _ProgressPhotosSectionState();
}

class _ProgressPhotosSectionState extends State<ProgressPhotosSection> {
  ProgressPhotoCategory _selectedCategory = ProgressPhotoCategory.front;
  String? _captureError;

  Future<void> _capture(bool fromCamera) async {
    final store = widget.localStore;
    if (store == null) return;
    HapticFeedback.lightImpact();
    setState(() => _captureError = null);
    try {
      final fileName = await store.captureAndSave(fromCamera: fromCamera);
      if (fileName == null || !mounted) return;
      widget.onPhotoCaptured(fileName, _selectedCategory);
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _captureError =
            'No pudimos acceder a la cámara o galería. Verifica los permisos.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _captureError = 'No se pudo guardar la foto en el dispositivo.';
      });
    }
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$d/$m/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final photos = widget.photos;

    final categoryPhotos = photos
        .where((p) => p.category == _selectedCategory)
        .toList(growable: false)
      ..sort((a, b) {
        final byTakenAt = a.takenAt.compareTo(b.takenAt);
        return byTakenAt != 0 ? byTakenAt : a.createdAt.compareTo(b.createdAt);
      });

    final ProgressPhoto? beforePhoto =
        categoryPhotos.length >= 2 ? categoryPhotos.first : null;
    final ProgressPhoto? afterPhoto =
        categoryPhotos.length >= 2 ? categoryPhotos.last : null;

    return Container(
      key: const ValueKey<String>('progress_photos_section'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.photo_camera_back_rounded,
                size: AppIconSize.sm,
                color: palette.accent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Fotos de progreso',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: AppIconSize.xs,
                color: palette.secondary,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  'Tus fotos se guardan únicamente en este dispositivo',
                  key: const ValueKey<String>('photos_privacy_note'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            children: ProgressPhotoCategory.values.map((cat) {
              final selected = cat == _selectedCategory;
              return ChoiceChip(
                label: Text(cat.labelEs),
                selected: selected,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedCategory = cat);
                },
                selectedColor: palette.accentSoft,
                backgroundColor: palette.surfaceElevated,
                side: BorderSide(
                  color: selected ? palette.accent : palette.border,
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('progress_photo_camera_btn'),
                  onPressed: () => _capture(true),
                  icon: const Icon(Icons.camera_alt_rounded),
                  label: const Text('Cámara'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('progress_photo_gallery_btn'),
                  onPressed: () => _capture(false),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('Galería'),
                ),
              ),
            ],
          ),
          if (_captureError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _captureError!,
              style: theme.textTheme.bodySmall?.copyWith(color: palette.danger),
            ),
          ],
          if (photos.isEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Aún no tienes fotos locales registradas. Captura tu primera referencia para comparar avances.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textMuted,
              ),
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final photo = photos[index];
                  return _PhotoThumbnailTile(
                    photo: photo,
                    localStore: widget.localStore,
                    dateLabel: _formatDate(photo.takenAt),
                    onDelete: () => widget.onPhotoDeleted(photo.id),
                  );
                },
              ),
            ),
          ],
          if (beforePhoto != null && afterPhoto != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Antes / Después',
              style: theme.textTheme.labelLarge?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: _ComparisonPane(
                    label: 'Antes · ${_formatDate(beforePhoto.takenAt)}',
                    photo: beforePhoto,
                    localStore: widget.localStore,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _ComparisonPane(
                    label: 'Después · ${_formatDate(afterPhoto.takenAt)}',
                    photo: afterPhoto,
                    localStore: widget.localStore,
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Sube al menos 2 fotos de esta vista en diferentes fechas para ver tu comparativa Antes / Después.',
              key: const ValueKey<String>('photos_comparison_hint'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotoThumbnailTile extends StatelessWidget {
  const _PhotoThumbnailTile({
    required this.photo,
    required this.localStore,
    required this.dateLabel,
    required this.onDelete,
  });

  final ProgressPhoto photo;
  final ProgressPhotoLocalStore? localStore;
  final String dateLabel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return SizedBox(
      width: 96,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: Container(
                color: palette.surfaceElevated,
                child: localStore == null
                    ? Center(
                        child: Icon(
                          Icons.image_outlined,
                          color: palette.textMuted,
                        ),
                      )
                    : FutureBuilder<File?>(
                        future: localStore!.resolveLocalFile(photo.fileName),
                        builder: (context, snapshot) {
                          final file = snapshot.data;
                          if (file != null) {
                            return Image.file(file, fit: BoxFit.cover);
                          }
                          return Center(
                            child: Icon(
                              Icons.image_outlined,
                              color: palette.textMuted,
                            ),
                          );
                        },
                      ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: InkWell(
              onTap: onDelete,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xxs),
                decoration: BoxDecoration(
                  color: palette.canvas.withValues(alpha: 0.75),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: AppIconSize.xs,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxs,
                vertical: AppSpacing.hairline,
              ),
              decoration: BoxDecoration(
                color: palette.canvas.withValues(alpha: 0.78),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadii.control),
                ),
              ),
              child: Text(
                '${photo.category.labelEs} · $dateLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.tabularFigures(
                  theme.textTheme.labelSmall?.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonPane extends StatelessWidget {
  const _ComparisonPane({
    required this.label,
    required this.photo,
    required this.localStore,
  });

  final String label;
  final ProgressPhoto photo;
  final ProgressPhotoLocalStore? localStore;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Container(
            height: 140,
            color: palette.surfaceElevated,
            child: localStore == null
                ? Center(
                    child: Icon(
                      Icons.image_outlined,
                      color: palette.textMuted,
                    ),
                  )
                : FutureBuilder<File?>(
                    future: localStore!.resolveLocalFile(photo.fileName),
                    builder: (context, snapshot) {
                      final file = snapshot.data;
                      if (file != null) {
                        return Image.file(file, fit: BoxFit.cover);
                      }
                      return Center(
                        child: Icon(
                          Icons.image_outlined,
                          color: palette.textMuted,
                        ),
                      );
                    },
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.tabularFigures(
            theme.textTheme.labelSmall?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        if (photo.weightKgSnapshot != null)
          Text(
            '${photo.weightKgSnapshot!.toStringAsFixed(1)} kg',
            style: AppTheme.tabularFigures(
              theme.textTheme.labelSmall?.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
