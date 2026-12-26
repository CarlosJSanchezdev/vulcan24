import 'package:url_launcher/url_launcher.dart';

/// Acciones de contacto telefónico entre cliente y técnico.
///
/// Centraliza la normalización de números colombianos y los esquemas
/// `tel:` / `sms:` / WhatsApp, para que las pantallas no dupliquen cadenas
/// mágicas ni vuelvan a dejar botones sin acción.
class ContactService {
  ContactService._();

  static const String _country = '57';

  /// Deja solo dígitos y aplica el prefijo de país cuando el número viene local.
  ///
  /// - `+57 300 123 4567` → `573001234567`
  /// - `3001234567` (10 dígitos, móvil Colombia) → `573001234567`
  /// - `573001234567` → sin cambios
  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith(_country) && digits.length >= 11) return digits;
    if (digits.length == 10) return '$_country$digits';
    return digits;
  }

  static Uri telUri(String phone) =>
      Uri(scheme: 'tel', path: '+${normalizePhone(phone)}');

  static Uri smsUri(String phone, {String? body}) => Uri(
        scheme: 'sms',
        path: '+${normalizePhone(phone)}',
        queryParameters: (body != null && body.isNotEmpty) ? {'body': body} : null,
      );

  static Uri whatsappUri(String phone, {String? text}) => Uri.parse(
        'https://wa.me/${normalizePhone(phone)}'
        '${(text != null && text.isNotEmpty) ? '?text=${Uri.encodeComponent(text)}' : ''}',
      );

  /// `true` si el sistema pudo abrir la app correspondiente.
  ///
  /// En web de escritorio `tel:`/`sms:` suelen fallar: las pantallas usan el
  /// resultado para ofrecer un fallback copiable.
  static Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Abre un URI externo (para acciones SOS con mensaje prellenado).
  static Future<bool> launchUri(Uri uri) => _launch(uri);

  static Future<bool> call(String phone) => _launch(telUri(phone));

  static Future<bool> sms(String phone, {String? body}) =>
      _launch(smsUri(phone, body: body));

  static Future<bool> whatsapp(String phone, {String? text}) =>
      _launch(whatsappUri(phone, text: text));

  /// URI de llamada al 123 (Colombia): sin prefijo de país.
  static Uri emergencyUri() => Uri(scheme: 'tel', path: '123');

  /// Llamada de emergencia al 123 (Colombia). No normaliza el número: debe
  /// marcar exactamente el 123.
  static Future<bool> callEmergency() => _launch(emergencyUri());
}
