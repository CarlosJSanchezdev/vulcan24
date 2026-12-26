import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/core/network/api_client.dart';
import 'package:roadassist/presentation/providers/auth_provider.dart';
import 'package:roadassist/presentation/screens/profile/profile_screen.dart';
import 'package:roadassist/presentation/themes/app_theme.dart';
import 'package:roadassist/presentation/widgets/app_bottom_nav.dart';

/// `AuthNotifier` llama a `getToken()` en su constructor y en test
/// `flutter_secure_storage` no tiene plugin. Con este cliente el token es null y
/// la comprobación de sesión no hace nada (mismo patrón que text_scaling_test).
class _NoStorageApiClient extends ApiClient {
  @override
  Future<String?> getToken() async => null;

  @override
  Future<void> setToken(String token) async {}

  @override
  Future<void> clearToken() async {}
}

void main() {
  testWidgets('Perfil: datos, enlaces legales, cerrar sesión y barra inferior',
      (tester) async {
    // 390 px de ancho => móvil (barra inferior visible); alto amplio para que
    // la ListView construya todas las secciones.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(_NoStorageApiClient())],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(size: const Size(390, 1400)),
              child: const ProfileScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Sin sesión, el perfil muestra el estado por defecto y el rol Cliente.
    expect(find.text('Usuario'), findsOneWidget);
    expect(find.text('Motociclista'), findsOneWidget);
    expect(find.text('Aviso legal'), findsOneWidget);
    expect(find.text('Política de privacidad'), findsOneWidget);

    // La barra inferior aparece en móvil y marca Perfil como activo.
    expect(find.byType(AppBottomNav), findsOneWidget);
    expect(find.byKey(const Key('bottom_nav_perfil')), findsOneWidget);

    // El resto de la pantalla está más abajo en la lista: desplazar.
    await tester.dragUntilVisible(
      find.text('Cerrar sesión'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    expect(find.text('Términos y condiciones'), findsOneWidget);
    expect(find.text('Aviso de cookies'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
