// Avisos nativos del navegador (Notification API) en web; no-op en nativo.
//
// Fase 1 de P4: no requiere credenciales ni Firebase. Funciona con la pestaña
// abierta (incluso en segundo plano). El push real con la app cerrada es la
// fase 2 (FCM), pendiente de credenciales.
export 'browser_notification_io.dart'
    if (dart.library.html) 'browser_notification_web.dart';
