import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/core/services/contact_service.dart';

void main() {
  group('ContactService.normalizePhone', () {
    test('número colombiano con formato humano → dígitos con prefijo', () {
      expect(ContactService.normalizePhone('+57 300 123 4567'), '573001234567');
      expect(ContactService.normalizePhone('300-123-4567'), '573001234567');
      expect(ContactService.normalizePhone('(300) 123 4567'), '573001234567');
    });

    test('móvil local de 10 dígitos recibe prefijo 57', () {
      expect(ContactService.normalizePhone('3001234567'), '573001234567');
    });

    test('número ya normalizado se deja igual', () {
      expect(ContactService.normalizePhone('573001234567'), '573001234567');
    });

    test('vacío o sin dígitos devuelve cadena vacía', () {
      expect(ContactService.normalizePhone(''), '');
      expect(ContactService.normalizePhone('sin teléfono'), '');
    });

    test('las URIs usan el número normalizado', () {
      expect(
        ContactService.telUri('3001234567').toString(),
        'tel:+573001234567',
      );
      expect(
        ContactService.smsUri('3001234567').toString(),
        'sms:+573001234567',
      );
      expect(
        ContactService.whatsappUri('+57 300 123 4567').toString(),
        'https://wa.me/573001234567',
      );
    });
  });
}
