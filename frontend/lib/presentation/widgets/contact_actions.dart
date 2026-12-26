import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/contact_service.dart';
import '../themes/app_theme.dart';

/// Botones de contacto con el técnico/cliente: llamar, SMS y WhatsApp.
///
/// - Si no hay teléfono, quedan deshabilitados con un `tooltip` que lo explica
///   (nunca un botón mudo).
/// - Si el lanzador falla (típico en navegadores de escritorio con `tel:`/`sms:`),
///   se muestra un diálogo con el número copiable y acceso directo a WhatsApp.
class ContactActions extends StatelessWidget {
  const ContactActions({
    super.key,
    required this.phone,
    required this.name,
  });

  /// Teléfono en cualquier formato; `null` o vacío deshabilita los botones.
  final String? phone;

  /// Nombre de la persona, para los `tooltip` accesibles.
  final String name;

  bool get _hasPhone => phone != null && phone!.trim().isNotEmpty;

  Future<void> _run(
    BuildContext context,
    Future<bool> Function(String) action,
  ) async {
    final p = phone;
    if (p == null || p.trim().isEmpty) return;

    final ok = await action(p);
    if (!ok && context.mounted) {
      await _showFallback(context, p);
    }
  }

  Future<void> _showFallback(BuildContext context, String rawPhone) async {
    final normalized = ContactService.normalizePhone(rawPhone);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Contactar a $name'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Este navegador no puede abrir el marcador. '
              'Puedes copiar el número o escribir por WhatsApp.',
            ),
            const SizedBox(height: AppSpacing.md),
            SelectableText(
              '+$normalized',
              style: AppTypography.title,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: '+$normalized'));
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Número copiado')),
                );
              }
            },
            child: const Text('Copiar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ContactService.whatsapp(rawPhone);
            },
            child: const Text('WhatsApp'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.phone),
          // Colores de marca por acción (sobre fondo claro, contraste AA).
          color: _hasPhone ? AppColors.success : null,
          tooltip: _hasPhone ? 'Llamar a $name' : 'Sin teléfono disponible',
          onPressed: _hasPhone ? () => _run(context, ContactService.call) : null,
        ),
        IconButton(
          icon: const Icon(Icons.sms_outlined),
          color: _hasPhone ? AppColors.primary : null,
          tooltip: _hasPhone ? 'Enviar SMS a $name' : 'Sin teléfono disponible',
          onPressed: _hasPhone ? () => _run(context, ContactService.sms) : null,
        ),
        IconButton(
          icon: const Icon(Icons.chat_bubble_outline),
          color: _hasPhone ? AppColors.teal : null,
          tooltip: _hasPhone ? 'WhatsApp a $name' : 'Sin teléfono disponible',
          onPressed:
              _hasPhone ? () => _run(context, ContactService.whatsapp) : null,
        ),
      ],
    );
  }
}
