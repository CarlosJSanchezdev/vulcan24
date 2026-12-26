import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/cookie_consent.dart';
import '../themes/app_theme.dart';

/// Enlaces al paquete legal. Se muestran al pie de Login y Register.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        _link(context, 'Aviso legal', '/legal/aviso'),
        _link(context, 'Privacidad', '/legal/privacidad'),
        _link(context, 'Cookies', '/legal/cookies'),
        _link(context, 'Términos', '/legal/terminos'),
      ],
    );
  }

  Widget _link(BuildContext context, String label, String route) {
    return TextButton(
      onPressed: () => context.push(route),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        textStyle: AppTypography.label,
        minimumSize: const Size(48, 48),
      ),
      child: Text(label),
    );
  }
}

/// Botón para volver a mostrar el banner de cookies (solo tiene efecto en web).
class CookiePreferenceButton extends StatelessWidget {
  const CookiePreferenceButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    return OutlinedButton.icon(
      onPressed: CookieConsent.reset,
      icon: const Icon(Icons.settings_backup_restore, size: 18),
      label: const Text('Cambiar preferencia de cookies'),
    );
  }
}
