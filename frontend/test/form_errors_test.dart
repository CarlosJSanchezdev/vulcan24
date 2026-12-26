import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/data/models/service_model.dart';
import 'package:roadassist/data/models/vehicle_model.dart';
import 'package:roadassist/presentation/providers/service_provider.dart';
import 'package:roadassist/presentation/screens/client/request_service_screen.dart';
import 'package:roadassist/presentation/themes/app_theme.dart';

/// Test del manejo de errores de formulario.
///
/// Regla del proyecto: los errores de validación se muestran **junto al control
/// que falla**, de forma persistente y anunciados (`liveRegion`). Un SnackBar
/// desaparece a los pocos segundos, no queda asociado al campo y un lector de
/// pantalla no puede volver a consultarlo.
///
/// Se montan las pantallas con los providers de datos sobrescritos para que el
/// test sea determinista (sin red).

Widget _host(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    ),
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

/// El botón de envío del rediseño es 'Confirmar asistencia' (UiPrimaryButton
/// envuelve un ElevatedButton).
final _submitButton = find.widgetWithText(ElevatedButton, 'Confirmar asistencia');

final _service = Service(
  id: 1,
  name: 'Grúa',
  basePrice: 60000,
  durationMinutes: 60,
  isActive: true,
);

void main() {
  group('Errores de validación inline', () {
    testWidgets('sin selección muestra errores junto a cada sección, no SnackBars',
        (tester) async {
      await tester.pumpWidget(
        _host(
          const RequestServiceScreen(),
          overrides: [
            vehiclesProvider.overrideWith((ref) async => [_vehicle]),
            servicesProvider.overrideWith((ref) async => [_service]),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Nada seleccionado todavía: no debe haber errores visibles.
      expect(find.text('Seleccione una motocicleta'), findsNothing);
      expect(find.text('Seleccione el tipo de servicio que necesita'), findsNothing);

      await tester.ensureVisible(_submitButton);
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      // Los dos errores aparecen a la vez: no obliga a corregir de uno en uno.
      expect(find.text('Seleccione una motocicleta'), findsOneWidget);
      expect(find.text('Seleccione el tipo de servicio que necesita'), findsOneWidget);

      // Y son persistentes: sobreviven a la duración de un SnackBar.
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Seleccione una motocicleta'), findsOneWidget);

      // No se usa SnackBar como canal de validación.
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('los errores se anuncian como liveRegion', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        _host(
          const RequestServiceScreen(),
          overrides: [
            vehiclesProvider.overrideWith((ref) async => [_vehicle]),
            servicesProvider.overrideWith((ref) async => [_service]),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(_submitButton);
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Seleccione una motocicleta'),
        findsOneWidget,
        reason: 'El error debe existir en el árbol de semántica',
      );

      handle.dispose();
    });

    testWidgets('al corregir una sección su error desaparece', (tester) async {
      await tester.pumpWidget(
        _host(
          const RequestServiceScreen(),
          overrides: [
            vehiclesProvider.overrideWith((ref) async => [_vehicle]),
            servicesProvider.overrideWith((ref) async => [_service]),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(_submitButton);
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Seleccione una motocicleta'), findsOneWidget);

      // Seleccionar el vehículo debe limpiar solo ese error.
      await tester.tap(find.text('Toyota Corolla (2022)'));
      await tester.pumpAndSettle();

      expect(find.text('Seleccione una motocicleta'), findsNothing);
      expect(find.text('Seleccione el tipo de servicio que necesita'), findsOneWidget);
    });
  });
}
