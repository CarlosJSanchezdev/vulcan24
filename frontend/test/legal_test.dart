import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/core/constants/legal_content.dart';
import 'package:roadassist/presentation/screens/legal/legal_page_screen.dart';
import 'package:roadassist/presentation/themes/app_theme.dart';
import 'package:roadassist/presentation/widgets/legal_links.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );

void main() {
  group('LegalContent', () {
    test('los 4 documentos tienen título y secciones con contenido', () {
      for (final doc in [
        LegalContent.avisoLegal,
        LegalContent.privacidad,
        LegalContent.cookies,
        LegalContent.terminos,
      ]) {
        expect(doc.title, isNotEmpty);
        expect(doc.updatedAt, isNotEmpty);
        expect(doc.sections, isNotEmpty);
        for (final section in doc.sections) {
          expect(section.title, isNotEmpty);
          expect(section.paragraphs.isNotEmpty || section.bullets.isNotEmpty,
              isTrue);
        }
      }
    });

    test('los placeholders de empresa existen para reemplazarlos', () {
      expect(LegalEntity.razonSocial, contains('['));
      expect(LegalEntity.nit, contains('['));
      expect(LegalEntity.email, contains('['));
    });
  });

  group('LegalPageScreen', () {
    testWidgets('muestra título, fecha y secciones', (tester) async {
      await tester.pumpWidget(
        _wrap(const LegalPageScreen(document: LegalContent.privacidad)),
      );

      expect(find.text('Política de privacidad'), findsOneWidget);
      expect(find.textContaining('Última actualización'), findsOneWidget);
      expect(find.text('1. Responsable del tratamiento'), findsOneWidget);
    });

    testWidgets('la página de cookies renderiza con su pie', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const LegalPageScreen(
            document: LegalContent.cookies,
            footer: CookiePreferenceButton(),
          ),
        ),
      );

      expect(find.text('Aviso de cookies'), findsOneWidget);
      expect(find.text('2. Qué almacenamos'), findsOneWidget);
      // En VM (no web) el botón de preferencia no aplica.
      expect(find.byType(OutlinedButton), findsNothing);
    });
  });

  group('LegalLinks', () {
    testWidgets('muestra los 4 enlaces legales', (tester) async {
      await tester.pumpWidget(_wrap(const Scaffold(body: LegalLinks())));

      expect(find.text('Aviso legal'), findsOneWidget);
      expect(find.text('Privacidad'), findsOneWidget);
      expect(find.text('Cookies'), findsOneWidget);
      expect(find.text('Términos'), findsOneWidget);
    });
  });
}
