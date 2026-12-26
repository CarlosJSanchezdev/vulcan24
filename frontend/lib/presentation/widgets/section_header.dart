import 'package:flutter/material.dart';
import '../themes/app_theme.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Expanded para que el título se ajuste en varias líneas en vez de
        // desbordar el Row cuando el texto crece (WCAG 1.4.4, al 200% el título
        // junto al botón de acción no cabía en una línea).
        Expanded(
          child: Text(
            title,
            // Consume la escala global en vez de fijar 18/700 suelto.
            style: AppTypography.title,
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            // Solo se anula el padding para alinear a la derecha. El área
            // táctil se deja en el mínimo de Material (48x48): con
            // `minimumSize: Size(0,0)` + `shrinkWrap` quedaba en ~20px de alto
            // e incumplía WCAG 2.2 AA 2.5.8 (24x24) y la guía de 48x48.
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}
