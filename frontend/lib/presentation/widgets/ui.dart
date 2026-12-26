import 'package:flutter/material.dart';
import '../themes/app_theme.dart';

/// Componentes base del rediseño Stitch (acciones pill, tarjetas r=20, badges
/// pastel, chips de filtro). Sustituyen a los controles Material genéricos en
/// las pantallas rediseñadas.

/// Badge pastel tipo pill (contenedor + on-contenedor, siempre AA).
class UiBadge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const UiBadge({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 4),
            ],
            Text(label, style: AppTypography.labelSm.copyWith(color: foreground)),
          ],
        ),
      ),
    );
  }
}

/// Botón primario (pill, azul). `expanded` llena el ancho; `loading` deshabilita
/// y muestra progreso.
class UiPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expanded;

  /// Fondo del botón. Por defecto el primario (azul); las tarjetas alternan
  /// azul/ink como en el diseño (primera solicitud destacada).
  final Color background;

  /// Alto del botón (52 por defecto; 44 en tarjetas compactas).
  final double height;

  const UiPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expanded = true,
    this.background = AppColors.primary,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final Widget child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        else if (icon != null) ...[
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 8),
        ],
        Text(label, style: AppTypography.labelLg.copyWith(color: Colors.white)),
      ],
    );

    return Semantics(
      button: true,
      enabled: onPressed != null && !loading,
      label: label,
      child: SizedBox(
        width: expanded ? double.infinity : null,
        height: height,
        child: ElevatedButton(
          onPressed: (onPressed == null || loading) ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: background,
            foregroundColor: Colors.white,
            elevation: 0,
            // El tema global fija `minimumSize: Size(double.infinity, 52)`;
            // para los botones de ancho contenido hay que anularlo, si no el
            // botón intenta ocupar todo el ancho y desborda un Row.
            minimumSize: expanded
                ? Size(double.infinity, height)
                : Size(0, height),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            disabledBackgroundColor: AppColors.primary.withOpacity(0.55),
            padding: const EdgeInsets.symmetric(horizontal: 24),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Chip de filtro tipo pestaña (seleccionado = ink/white; sin seleccionar =
/// blanco + borde + ink-muted). No usa color como única señal: cambia fondo,
/// texto y borde.
class UiFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const UiFilterChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? AppColors.textPrimary : AppColors.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? AppColors.textPrimary : AppColors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                label,
                style: AppTypography.labelSm.copyWith(
                  color: selected ? AppColors.onDark : AppColors.inkMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta blanca estándar (radio 20, borde sutil, sombra mínima).
class UiCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final BorderSide side;

  const UiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.color = AppColors.card,
    this.side = const BorderSide(color: AppColors.border),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: side.color, width: side.width),
        boxShadow: AppColors.softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
  }
}

/// Tarjeta oscura (ink) para heros y bloques de alto contraste.
class UiDarkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const UiDarkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: const [
          BoxShadow(color: Color(0x1A101828), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: child,
    );
  }
}

/// Botón circular blanco de cabecera (rediseño Stitch): 44 px, borde sutil.
/// Usa `IconButton` por dentro para conservar `tooltip` y el área táctil.
class UiCircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;

  const UiCircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.background = AppColors.card,
    this.foreground = AppColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border),
      ),
      child: IconButton(
        icon: Icon(icon, size: 20),
        color: foreground,
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Modales del rediseño (F6/Stitch): fondo oscuro, tarjeta blanca r=24, chip,
// título, cierre, campos rellenos con etiqueta arriba y acciones pill.
// ---------------------------------------------------------------------------

/// Contenedor de diálogo del rediseño: tarjeta blanca r=24 con chip opcional,
/// título, botón de cierre circular y contenido.
class UiDialogShell extends StatelessWidget {
  final String? chip;
  final String title;
  final Widget child;
  final VoidCallback? onClose;

  const UiDialogShell({
    super.key,
    this.chip,
    required this.title,
    required this.child,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 42),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetAnimationDuration: const Duration(milliseconds: 160),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (chip != null) ...[
                          UiBadge(
                            label: chip!,
                            background: AppColors.primaryContainer,
                            foreground: AppColors.onPrimaryContainer,
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(title,
                            style: AppTypography.headlineLg
                                .copyWith(color: AppColors.textPrimary)),
                      ],
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Cerrar',
                    child: InkWell(
                      onTap: onClose ?? () => Navigator.pop(context),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surface,
                        ),
                        child: const Icon(Icons.close_rounded,
                            size: 20, color: AppColors.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiqueta de campo del modal (encima del input, como en Stitch).
class UiFieldLabel extends StatelessWidget {
  final String label;
  final Widget child;

  const UiFieldLabel({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label,
            style: AppTypography.labelSm.copyWith(
                color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Decoración de input para modales: relleno `surface`, borde sutil, radio pill
/// y sin label flotante (la etiqueta va arriba con [UiFieldLabel]).
InputDecoration uiModalInputDecoration({
  String? hintText,
  IconData? prefixIcon,
  String? suffixText,
  Widget? suffixIcon,
}) {
  final baseBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.pill),
    borderSide: const BorderSide(color: AppColors.border),
  );
  return InputDecoration(
    hintText: hintText,
    hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.inkMuted),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 18, color: AppColors.inkMuted),
    prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 20),
    suffixText: suffixText,
    suffixStyle: AppTypography.bodyMd.copyWith(color: AppColors.inkMuted),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: AppColors.surface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    border: baseBorder,
    enabledBorder: baseBorder,
    disabledBorder: baseBorder,
    errorBorder: baseBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.danger)),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
    ),
  );
}

/// Fila de acciones de modal: "Cancelar" (pill gris) + acción primaria.
class UiModalActions extends StatelessWidget {
  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback? onCancel;
  final VoidCallback? onConfirm;
  final bool loading;

  const UiModalActions({
    super.key,
    this.cancelLabel = 'Cancelar',
    required this.confirmLabel,
    this.onCancel,
    this.onConfirm,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 104,
          height: 52,
          child: ElevatedButton(
            onPressed: onCancel ?? () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE9EAEC),
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              shape: const StadiumBorder(),
              padding: EdgeInsets.zero,
              textStyle: AppTypography.labelLg,
            ),
            child: Text(cancelLabel),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: UiPrimaryButton(
            label: confirmLabel,
            loading: loading,
            onPressed: onConfirm,
          ),
        ),
      ],
    );
  }
}

/// Opción seleccionable de modal (p. ej. roles): radio + título + descripción.
/// Seleccionada = borde primario + fondo `primaryContainer` suave + radio azul.
class UiOptionCard extends StatelessWidget {
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  const UiOptionCard({
    super.key,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: selected
            ? AppColors.primaryContainer.withOpacity(0.55)
            : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppColors.primary : AppColors.inkMuted,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: AppTypography.titleMd
                              .copyWith(color: AppColors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(description,
                          style: AppTypography.bodySm
                              .copyWith(color: AppColors.inkMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
