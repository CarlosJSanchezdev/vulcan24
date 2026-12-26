import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/core/network/api_client.dart';
import 'package:roadassist/data/models/service_model.dart';
import 'package:roadassist/data/models/vehicle_model.dart';
import 'package:roadassist/presentation/providers/auth_provider.dart';
import 'package:roadassist/presentation/providers/service_provider.dart';
import 'package:roadassist/presentation/screens/auth/login_screen.dart';
import 'package:roadassist/presentation/screens/auth/register_screen.dart';
import 'package:roadassist/presentation/screens/client/request_service_screen.dart';
import 'package:roadassist/presentation/themes/app_theme.dart';
import 'package:roadassist/presentation/widgets/empty_state.dart';
import 'package:roadassist/presentation/widgets/metric_card.dart';
import 'package:roadassist/presentation/widgets/section_header.dart';
import 'package:roadassist/presentation/widgets/status_badge.dart';

/// Test de escalado de texto — WCAG 2.2 AA 1.4.4 (Redimensionar texto).
///
/// El criterio exige que el contenido siga siendo legible y **no se pierda
/// información** al ampliar el texto hasta el 200%, sin ayuda de tecnología de
/// asistencia. En Flutter el síntoma típico de incumplimiento es un
/// `RenderFlex overflowed` (los `Row` con texto sin `Expanded`/`Flexible`), que
/// en un widget test se recoge con `tester.takeException()`.
///
/// Se renderiza a 100%, 150% y 200% sobre el tema real.

const _statuses = <String>[
  'pending',
  'assigned',
  'on_way',
  'on_site',
  'in_progress',
  'finished',
  'cancelled',
];

/// `AuthNotifier` (que crean Login/Register al observar `authStateProvider`)
/// llama a `getToken()` en su constructor **sin** try/catch, y en test
/// `flutter_secure_storage` no tiene plugin. Con este cliente el token es null y
/// la comprobación de sesión no hace nada. `NotificationService.onTokenRefresh`
/// ya devuelve un stream vacío si Firebase no está inicializado, así que el
/// `AuthNotifier` real es seguro en test.
class _NoStorageApiClient extends ApiClient {
  @override
  Future<String?> getToken() async => null;

  @override
  Future<void> setToken(String token) async {}

  @override
  Future<void> clearToken() async {}
}

Widget _host(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(_NoStorageApiClient()),
      ...overrides,
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: child),
    ),
  );
}

/// Muestra del sistema de diseño, equivalente a la de `accessibility_test`.
Widget _designSystemSample() {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final status in _statuses)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              StatusBadge(status: status),
              const SizedBox(width: 8),
              StatusBadge(status: status, small: true),
            ],
          ),
        ),
      const SizedBox(height: 8),
      const Row(
        children: [
          MetricCard(
            icon: Icons.schedule_rounded,
            value: '3',
            label: 'Disponibles',
            color: AppColors.warning,
          ),
          SizedBox(width: 12),
          MetricCard(
            icon: Icons.build_rounded,
            value: '2',
            label: 'En proceso',
            color: AppColors.primary,
          ),
          SizedBox(width: 12),
          MetricCard(
            icon: Icons.check_circle_rounded,
            value: '5',
            label: 'Hechos',
            color: AppColors.success,
          ),
        ],
      ),
      const SizedBox(height: 16),
      SectionHeader(
        title: 'Solicitudes recientes',
        actionLabel: 'Ver todas',
        onAction: () {},
      ),
      const SizedBox(height: 16),
      ElevatedButton(onPressed: () {}, child: const Text('Solicitar servicio')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () {}, child: const Text('Cancelar solicitud')),
      const SizedBox(height: 8),
      TextButton(onPressed: () {}, child: const Text('Pagar con Wompi')),
      const SizedBox(height: 16),
      const TextField(
        decoration: InputDecoration(
          labelText: 'Correo electrónico',
          hintText: 'tu@correo.com',
        ),
      ),
      const SizedBox(height: 16),
      EmptyState(
        icon: Icons.inbox_rounded,
        title: 'Sin solicitudes',
        subtitle: 'Cuando pidas un servicio aparecerá aquí',
        actionLabel: 'Solicitar',
        onAction: () {},
      ),
    ],
  );
}

final _vehicle = Vehicle(
  id: 1,
  brand: 'Toyota',
  model: 'Corolla',
  year: 2022,
  plate: 'ABC123',
  fuelType: 'gasoline',
  vehicleType: 'car',
);

final _service = Service(
  id: 1,
  name: 'Mantenimiento preventivo',
  basePrice: 75000,
  durationMinutes: 40,
  isActive: true,
);

final _requestServiceOverrides = [
  vehiclesProvider.overrideWith((ref) async => [_vehicle]),
  servicesProvider.overrideWith((ref) async => [_service]),
];

void main() {
  for (final scale in <double>[1.0, 1.5, 2.0]) {
    final label = '${(scale * 100).round()}%';

    group('Escalado de texto al $label', () {
      setUp(() => TestWidgetsFlutterBinding.ensureInitialized());

      testWidgets('el sistema de diseño no desborda ni pierde contenido',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(_host(
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _designSystemSample(),
          ),
        ));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'Desborde de layout con el texto al $label');

        // El contenido sigue presente (1.4.4 exige no perder información).
        expect(find.text('Solicitar servicio'), findsOneWidget);
        // Cada estado se pinta dos veces (badge normal y `small`).
        expect(find.text('Finalizado'), findsNWidgets(2));
      });

      testWidgets('LoginScreen no desborda', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(_host(const LoginScreen()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'LoginScreen desborda al $label');
        expect(find.text('Iniciar sesión'), findsWidgets);
      });

      testWidgets('RegisterScreen no desborda', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(_host(const RegisterScreen()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'RegisterScreen desborda al $label');
      });

      testWidgets('RequestServiceScreen no desborda', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(_host(
          const RequestServiceScreen(),
          overrides: _requestServiceOverrides,
        ));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'RequestServiceScreen desborda al $label');
      });
    });
  }
}
