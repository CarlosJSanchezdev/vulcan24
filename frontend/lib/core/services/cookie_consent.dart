// Almacenamiento del consentimiento de cookies con implementación por plataforma.
//
// El banner de cookies (`web/cookie-consent.js`) escribe la clave `cookie_consent`
// en localStorage. Desde Flutter solo hace falta poder borrarla (cambiar la
// preferencia): en web se limpia y se recarga; en nativo no aplica.
export 'cookie_consent_io.dart'
    if (dart.library.html) 'cookie_consent_web.dart';
