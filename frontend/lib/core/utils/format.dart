/// Formato de moneda y códigos del rediseño (COP, estilo Colombia).
library;

/// `25000` → `\$25.000` (agrupación de miles con punto).
String formatCop(num value) {
  final s = value.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '\$$buf';
}

/// `42` → `SOL-#0042`.
String solId(int id) => 'SOL-#${id.toString().padLeft(4, '0')}';
