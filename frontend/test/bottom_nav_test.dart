import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roadassist/presentation/themes/app_theme.dart';
import 'package:roadassist/presentation/widgets/app_bottom_nav.dart';

/// Barra inferior (pill) del rediseño Stitch: pestañas por rol, acción central
/// (FAB), visible en todos los anchos (D2), accesibilidad y escalado de texto.

const _mobile = Size(390, 844);
const _desktop = Size(1024, 768);

String _routeFor(String role, AppTab tab) {
  if (tab == AppTab.inicio) return '/';
  if (tab == AppTab.perfil) return '/profile';
  switch (role) {
    case 'technician':
      return tab == AppTab.segunda
          ? '/technician/available'
          : '/technician/requests';
    case 'admin':
      return tab == AppTab.segunda ? '/admin/users' : '/admin/services';
    case 'service_center':
      return '/profile';
    case 'client':
    default:
      return tab == AppTab.segunda ? '/vehicles' : '/requests';
  }
}

Widget _page(String role, AppTab tab, String title) {
  return Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(child: Text('PÁGINA $title')),
    bottomNavigationBar: AppBottomNav(current: tab, role: role),
  );
}

Widget _app({
  required String role,
  AppTab initial = AppTab.inicio,
  Size size = _mobile,
}) {
  final router = GoRouter(
    initialLocation: _routeFor(role, initial),
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => _page(role, AppTab.inicio, 'INICIO'),
      ),
      GoRoute(
        path: '/vehicles',
        builder: (_, __) => _page(role, AppTab.segunda, 'MOTOS'),
      ),
      GoRoute(
        path: '/requests',
        builder: (_, __) => _page(role, AppTab.tercera, 'SOLICITUDES'),
      ),
      GoRoute(
        path: '/profile',
        builder: (_, __) => _page(role, AppTab.perfil, 'PERFIL'),
      ),
      GoRoute(
        path: '/technician/available',
        builder: (_, __) => _page(role, AppTab.segunda, 'DISPONIBLES'),
      ),
      GoRoute(
        path: '/technician/requests',
        builder: (_, __) => _page(role, AppTab.tercera, 'MIS SERVICIOS'),
      ),
      GoRoute(
        path: '/admin/users',
        builder: (_, __) => _page(role, AppTab.segunda, 'USUARIOS'),
      ),
      GoRoute(
        path: '/admin/services',
        builder: (_, __) => _page(role, AppTab.tercera, 'SERVICIOS'),
      ),
      GoRoute(
        path: '/request-service',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('PÁGINA SOLICITAR')),
        ),
      ),
      GoRoute(
        path: '/admin/tariffs',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('PÁGINA TARIFAS')),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  return ProviderScope(
    child: MaterialApp.router(
      routerConfig: router,
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(size: size),
        child: child!,
      ),
    ),
  );
}

void main() {
  testWidgets('cliente: Inicio · Motos · [Solicitar] · Solicitudes · Perfil',
      (tester) async {
    await tester.pumpWidget(_app(role: 'client'));
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Motos'), findsOneWidget);
    expect(find.text('Solicitudes'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('PÁGINA INICIO'), findsOneWidget);

    await tester.tap(find.text('Motos'));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA MOTOS'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bottom_nav_tercera')));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA SOLICITUDES'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bottom_nav_perfil')));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA PERFIL'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bottom_nav_inicio')));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA INICIO'), findsOneWidget);

    // El botón central es una acción (push), no una pestaña.
    await tester.tap(find.byKey(const Key('bottom_nav_center')));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA SOLICITAR'), findsOneWidget);
  });

  testWidgets('técnico: Disponibles · [Ubicación] · Mis servicios',
      (tester) async {
    await tester.pumpWidget(_app(role: 'technician'));
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Disponibles'), findsOneWidget);
    expect(find.text('Mis servicios'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);

    await tester.tap(find.text('Disponibles'));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA DISPONIBLES'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bottom_nav_tercera')));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA MIS SERVICIOS'), findsOneWidget);
  });

  testWidgets('admin: Usuarios · [Tarifas] · Servicios', (tester) async {
    await tester.pumpWidget(_app(role: 'admin'));
    await tester.pumpAndSettle();

    expect(find.text('Usuarios'), findsOneWidget);
    expect(find.text('Servicios'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bottom_nav_center')));
    await tester.pumpAndSettle();
    expect(find.text('PÁGINA TARIFAS'), findsOneWidget);
  });

  testWidgets('centro de servicio: solo Inicio · Perfil, sin botón central',
      (tester) async {
    await tester.pumpWidget(_app(role: 'service_center'));
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Motos'), findsNothing);
    expect(find.byKey(const Key('bottom_nav_center')), findsNothing);
  });

  testWidgets('la barra es visible también en escritorio (D2)', (tester) async {
    await tester.pumpWidget(_app(role: 'client', size: _desktop));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('bottom_nav_inicio')), findsOneWidget);
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('PÁGINA INICIO'), findsOneWidget);
  });

  testWidgets('semántica: botón, etiqueta y estado seleccionado', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(role: 'client'));
    await tester.pumpAndSettle();

    final inicio = tester.getSemantics(find.bySemanticsLabel('Inicio'));
    expect(
      inicio,
      matchesSemantics(
        label: 'Inicio',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );

    final perfil = tester.getSemantics(find.bySemanticsLabel('Perfil'));
    expect(
      perfil,
      matchesSemantics(
        label: 'Perfil',
        isButton: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );

    final centro =
        tester.getSemantics(find.bySemanticsLabel('Solicitar asistencia'));
    expect(
      centro,
      matchesSemantics(
        label: 'Solicitar asistencia',
        isButton: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('la barra cumple las guías de accesibilidad', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(role: 'client'));
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('al 200% de escalado los labels no desbordan', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(_app(role: 'client'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'La barra inferior desborda al 200%');
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Motos'), findsOneWidget);
    expect(find.text('Solicitudes'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
  });
}
