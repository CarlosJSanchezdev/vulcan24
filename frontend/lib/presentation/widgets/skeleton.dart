import 'package:flutter/material.dart';

import '../themes/app_theme.dart';

/// Esqueleto de carga con pulso suave.
///
/// Sustituye al `CircularProgressIndicator` centrado: un spinner en medio de la
/// nada se percibe más lento que ver la forma de lo que va a aparecer.
///
/// Es puramente decorativo, así que se excluye del árbol de semántica; el estado
/// de carga se anuncia con un `Semantics(label: 'Cargando…', liveRegion: true)`
/// colocado por quien lo usa.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.45 + (_controller.value * 0.35), // 0.45 → 0.80
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Bloque gris base del esqueleto.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 12,
    this.radius = AppRadius.sm,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Tarjeta fantasma con la misma silueta que una fila de solicitud.
class SkeletonRequestCard extends StatelessWidget {
  const SkeletonRequestCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          SkeletonBox(width: 44, height: 44, radius: AppRadius.md),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 130, height: 13),
                SizedBox(height: AppSpacing.sm),
                SkeletonBox(width: 80, height: 10),
              ],
            ),
          ),
          SizedBox(width: AppSpacing.md),
          SkeletonBox(width: 64, height: 22, radius: AppRadius.sm),
        ],
      ),
    );
  }
}

/// Lista de esqueletos con anuncio accesible de "cargando".
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 3, this.label = 'Cargando…'});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      liveRegion: true,
      child: Skeleton(
        child: Column(
          children: List.generate(count, (_) => const SkeletonRequestCard()),
        ),
      ),
    );
  }
}
