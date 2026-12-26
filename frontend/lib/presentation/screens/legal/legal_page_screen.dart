import 'package:flutter/material.dart';

import '../../../core/constants/legal_content.dart';
import '../../themes/app_theme.dart';

/// Pantalla reutilizable para mostrar un documento legal.
///
/// El contenido viene de [LegalContent]; `footer` permite añadir acciones
/// específicas (p. ej. "Cambiar preferencia de cookies").
class LegalPageScreen extends StatelessWidget {
  const LegalPageScreen({super.key, required this.document, this.footer});

  final LegalDocument document;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: Text(document.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Última actualización: ${document.updatedAt}',
              style: AppTypography.label,
            ),
            const SizedBox(height: AppSpacing.lg),
            for (final section in document.sections) ...[
              Semantics(
                header: true,
                child: Text(section.title, style: AppTypography.title),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final paragraph in section.paragraphs) ...[
                Text(paragraph, style: AppTypography.body),
                const SizedBox(height: AppSpacing.sm),
              ],
              for (final bullet in section.bullets) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  ', style: AppTypography.body),
                    Expanded(child: Text(bullet, style: AppTypography.body)),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
            if (footer != null) ...[
              const SizedBox(height: AppSpacing.lg),
              footer!,
            ],
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}
