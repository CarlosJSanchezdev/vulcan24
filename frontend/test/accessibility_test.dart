import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/presentation/themes/app_theme.dart';
import 'package:roadassist/presentation/widgets/empty_state.dart';
import 'package:roadassist/presentation/widgets/metric_card.dart';
import 'package:roadassist/presentation/widgets/section_header.dart';
import 'package:roadassist/presentation/widgets/status_badge.dart';

/// Test de accesibilidad del sistema de diseño.
///
/// Alcance: los widgets reutilizables (`StatusBadge`, `MetricCard`,
/// `SectionHeader`, `EmptyState`, botones e inputs) más la configuración de
/// localización. Monta el tema real (`AppTheme.lightTheme`) para que las guías
/// evalúen exactamente el contraste que ve el usuario y no una aproximación.
///
/// No cubre pantallas completas a propósito: dependen de red, `flutter_secure_storage`
/// y Firebase, lo que haría el test no determinista. La verificación de pantalla
/// completa se hace con TalkBack/VoiceOver.

const _statuses = <String>[
  'pending',
  'assigned',
  'on_way',
  'on_site',
  'in_progress',
  'finished',
  'cancelled',
];

/// Monta un widget con el tema y la localización reales de la app.
Widget _host(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );

/// Muestra representativa del sistema de diseño tal como se usa en la app.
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

/// Luminancia relativa según WCAG 2.x.
double _relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.red / 255.0) +
      0.7152 * channel(c.green / 255.0) +
      0.0722 * channel(c.blue / 255.0);
}

/// Ratio de contraste WCAG entre dos colores opacos (1:1 a 21:1).
double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void _expectRatio(Color fg, Color bg, {required double min, required String label}) {
  final ratio = _contrastRatio(fg, bg);
  expect(
    ratio,
    greaterThanOrEqualTo(min),
    reason: '$label: ratio ${ratio.toStringAsFixed(2)}:1, mínimo $min:1',
  );
}

void main() {
  group('Localización', () {
    testWidgets('es_CO está soportado por los delegates de Material',
        (tester) async {
      // Si es_CO no estuviera soportado, Flutter caería silenciosamente a
      // inglés y todo el texto interno de Material (toolbar de copiar/pegar,
      // etiquetas de diálogos) volvería al inglés.
      expect(
        GlobalMaterialLocalizations.delegate
            .isSupported(const Locale('es', 'CO')),
        isTrue,
      );
    });

    testWidgets('los textos internos de Material se resuelven en español',
        (tester) async {
      await tester.pumpWidget(_host(const Text('x')));

      final localizations =
          MaterialLocalizations.of(tester.element(find.text('x')));

      expect(
        localizations,
        isA<GlobalMaterialLocalizations>(),
        reason: 'Sin delegates, Material usa DefaultMaterialLocalizations (inglés)',
      );
      expect(localizations.okButtonLabel, isNot('OK'));
      expect(localizations.cancelButtonLabel, isNot('Cancel'));
    });
  });

  group('Contraste — WCAG 2.2 AA 1.4.3', () {
    // La paleta es la fuente del contraste: estos ratios se verifican como
    // números puros (sin renderizar) para que cualquier cambio de color que
    // rompa el umbral falle aquí, aunque el widget afectado no esté en el test.
    group('ratios de AppColors', () {
      test('los 7 estados del StatusBadge cumplen 4.5:1', () {
        for (final status in _statuses) {
          _expectRatio(
            StatusBadge.getColor(status),
            StatusBadge.getBackgroundColor(status),
            min: 4.5,
            label: 'StatusBadge($status)',
          );
        }
      });

      test('texto claro sobre fondos de marca cumple 4.5:1', () {
        const pairs = {
          'primary': AppColors.primary,
          'secondary': AppColors.secondary,
          'success': AppColors.success,
          'danger': AppColors.danger,
          'warning': AppColors.warning,
          'purple': AppColors.purple,
          'teal': AppColors.teal,
          'successDark': AppColors.successDark,
          'navy': AppColors.navy,
          'rating': AppColors.rating,
        };
        pairs.forEach((name, color) {
          _expectRatio(Colors.white, color, min: 4.5, label: 'blanco sobre $name');
        });
      });

      test('texto secundario cumple sobre blanco y sobre surface', () {
        _expectRatio(AppColors.textSecondary, Colors.white,
            min: 4.5, label: 'textSecondary/blanco');
        _expectRatio(AppColors.textSecondary, AppColors.surface,
            min: 4.5, label: 'textSecondary/surface');
        _expectRatio(AppColors.textPrimary, Colors.white,
            min: 4.5, label: 'textPrimary/blanco');
      });

      test('bordes de input cumplen 3:1 (WCAG 1.4.11)', () {
        _expectRatio(AppColors.inputBorder, Colors.white,
            min: 3.0, label: 'inputBorder/blanco');
        _expectRatio(AppColors.inputBorder, AppColors.surface,
            min: 3.0, label: 'inputBorder/surface');
      });

      test('tokens del rediseño Stitch cumplen contraste', () {
        _expectRatio(AppColors.onPrimaryContainer, AppColors.primaryContainer,
            min: 4.5, label: 'onPrimaryContainer/primaryContainer');
        _expectRatio(AppColors.onSurfaceContainer, AppColors.surfaceContainer,
            min: 4.5, label: 'onSurfaceContainer/surfaceContainer');
        _expectRatio(AppColors.onSuccessContainer, AppColors.successContainer,
            min: 4.5, label: 'onSuccessContainer/successContainer');
        _expectRatio(AppColors.onWarningContainer, AppColors.warningContainer,
            min: 4.5, label: 'onWarningContainer/warningContainer');
        _expectRatio(AppColors.onDangerContainer, AppColors.dangerContainer,
            min: 4.5, label: 'onDangerContainer/dangerContainer');
        _expectRatio(AppColors.onDark, AppColors.darkCard,
            min: 4.5, label: 'onDark/darkCard');
        _expectRatio(AppColors.onDarkMuted, AppColors.darkCard,
            min: 4.5, label: 'onDarkMuted/darkCard');
        _expectRatio(AppColors.inkMuted, AppColors.surface,
            min: 4.5, label: 'inkMuted/surface');
        _expectRatio(AppColors.inkMuted, AppColors.card,
            min: 4.5, label: 'inkMuted/card');
      });

      test('acentos sobre fondos *Light cumplen 4.5:1', () {
        _expectRatio(AppColors.warning, AppColors.warningLight,
            min: 4.5, label: 'warning/warningLight');
        _expectRatio(AppColors.successDark, AppColors.successLight,
            min: 4.5, label: 'successDark/successLight');
        _expectRatio(AppColors.danger, AppColors.dangerLight,
            min: 4.5, label: 'danger/dangerLight');
        _expectRatio(AppColors.navy, AppColors.primaryLight,
            min: 4.5, label: 'navy/primaryLight');
        _expectRatio(AppColors.purple, AppColors.purpleLight,
            min: 4.5, label: 'purple/purpleLight');
        _expectRatio(AppColors.teal, AppColors.tealLight,
            min: 4.5, label: 'teal/tealLight');
      });
    });

    testWidgets('los 7 estados del StatusBadge cumplen 4.5:1 (renderizado)', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        _host(
          Column(
            children: [
              for (final status in _statuses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: StatusBadge(status: status),
                ),
            ],
          ),
        ),
      );

      await expectLater(tester, meetsGuideline(textContrastGuideline));

      handle.dispose();
    });

    testWidgets('el sistema de diseño completo cumple contraste', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(_host(_designSystemSample()));

      await expectLater(tester, meetsGuideline(textContrastGuideline));

      handle.dispose();
    });
  });

  group('Área táctil y nombres — WCAG 2.2 AA 2.5.8 / 4.1.2', () {
    testWidgets('todos los controles tienen nombre accesible', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        _host(
          Column(
            children: [
              // Los mismos botones de solo icono que usa la app.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Actualizar',
                    onPressed: () {},
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout_rounded),
                    tooltip: 'Cerrar sesión',
                    onPressed: () {},
                  ),
                  IconButton(
                    icon: const Icon(Icons.visibility_outlined),
                    tooltip: 'Mostrar contraseña',
                    onPressed: () {},
                  ),
                ],
              ),
              _designSystemSample(),
            ],
          ),
        ),
      );

      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      handle.dispose();
    });

    testWidgets('los controles alcanzan el área táctil mínima', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(_host(_designSystemSample()));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      handle.dispose();
    });

    testWidgets('la guía sí detecta un botón de icono sin nombre (control negativo)',
        (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        _host(
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {},
          ),
        ),
      );

      Object? failure;
      try {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } catch (error) {
        failure = error;
      }

      expect(
        failure,
        isNotNull,
        reason: 'Si esto pasa, la guía no detecta nada y los tests '
            'positivos de nombres accesibles serían vacuos',
      );

      handle.dispose();
    });
  });
}
