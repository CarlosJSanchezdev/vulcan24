import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}