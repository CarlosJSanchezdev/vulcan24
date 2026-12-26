// Almacenamiento del JWT con implementación por plataforma.
//
// - Web: **solo memoria**; el JWT persistente viaja en una cookie **HttpOnly**
//   que JavaScript no puede leer (S10 del informe de seguridad). La sesión se
//   restaura al recargar con `/auth/me` + `withCredentials`.
// - Android/iOS: `flutter_secure_storage` (almacenamiento cifrado).
//
// Nota histórica: antes web usaba `shared_preferences` (localStorage). Se
// descartó por riesgo de robo del token vía XSS.
export 'token_store_io.dart' if (dart.library.html) 'token_store_web.dart';
