import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'presentation/providers/router_provider.dart';
import 'presentation/themes/app_theme.dart';
import 'core/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  if (kIsWeb) {
    debugPrint('Web platform detected - skipping Firebase initialization for UI testing');
  } else {
    try {
      await Firebase.initializeApp();
      final notificationService = NotificationService();
      await notificationService.initialize();
    } catch (e) {
      debugPrint('Firebase initialization failed (non-blocking for web): $e');
    }
  }

  runApp(
    const ProviderScope(
      child: RoadAssistApp(),
    ),
  );
}

class RoadAssistApp extends ConsumerWidget {
  const RoadAssistApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'RoadAssist Colombia',
      theme: AppTheme.lightTheme,
      // La app es solo en español: se fija el locale en vez de depender del
      // dispositivo, para que los textos internos de Material (toolbar de
      // copiar/pegar, etiquetas de diálogos, anuncios de Semantics) se sirvan
      // siempre en español y no en inglés.
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      // Rediseño (D2): la app vive en una columna centrada (máx. 448 px). En
      // viewports mayores se centra sobre `canvas` y la barra inferior sigue
      // visible (ya no se oculta en escritorio).
      builder: (context, child) => ColoredBox(
        color: AppColors.canvas,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}