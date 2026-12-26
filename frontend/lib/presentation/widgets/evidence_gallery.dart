import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models/evidence_model.dart';
import '../themes/app_theme.dart';

/// Galería de evidencias antes/después del servicio.
///
/// No pinta nada si no hay evidencias. Decodifica el data URL base64 del backend
/// y usa `cacheWidth` para no cargar en memoria imágenes de varios MB.
class EvidenceGallery extends StatelessWidget {
  const EvidenceGallery({super.key, required this.evidences, this.title = 'Evidencias del servicio'});

  final List<Evidence> evidences;
  final String title;

  @override
  Widget build(BuildContext context) {
    if (evidences.isEmpty) return const SizedBox.shrink();

    // Última evidencia de cada tipo (si se suben varias, se muestra la reciente).
    Evidence? before;
    Evidence? after;
    for (final e in evidences) {
      if (e.isBefore) before = e;
      if (e.isAfter) after = e;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTypography.title),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _EvidenceThumb(
                    label: 'Antes',
                    evidence: before,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _EvidenceThumb(
                    label: 'Después',
                    evidence: after,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EvidenceThumb extends StatelessWidget {
  const _EvidenceThumb({required this.label, required this.evidence});

  final String label;
  final Evidence? evidence;

  Uint8List? _decode() {
    final e = evidence;
    if (e == null || e.filePath.isEmpty) return null;
    try {
      return base64Decode(e.base64Payload);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decode();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: bytes != null
                ? Image.memory(
                    bytes,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    errorBuilder: (_, __, ___) => _placeholder('Imagen no válida'),
                  )
                : _placeholder('Sin foto'),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(label, style: AppTypography.label, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _placeholder(String text) {
    return Container(
      color: AppColors.surface,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.photo_outlined, color: AppColors.textSecondary, size: 28),
          const SizedBox(height: 4),
          Text(text, style: AppTypography.label),
        ],
      ),
    );
  }
}
