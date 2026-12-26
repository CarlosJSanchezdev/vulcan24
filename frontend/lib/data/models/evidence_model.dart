/// Evidencia fotográfica (antes/después) de un servicio.
///
/// El backend guarda la imagen como data URL base64 en `file_path`
/// (`data:image/jpeg;base64,...`), así que se puede renderizar directamente.
class Evidence {
  final int id;
  final String type; // 'before' | 'after'
  final String filePath;
  final String? notes;
  final DateTime? createdAt;

  const Evidence({
    required this.id,
    required this.type,
    required this.filePath,
    this.notes,
    this.createdAt,
  });

  factory Evidence.fromJson(Map<String, dynamic> json) {
    return Evidence(
      id: json['id'],
      type: json['type'] ?? '',
      filePath: json['file_path'] ?? '',
      notes: json['notes'],
      createdAt:
          json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
    );
  }

  bool get isBefore => type == 'before';
  bool get isAfter => type == 'after';

  /// Extrae la parte base64 de un data URL (o devuelve el string tal cual si
  /// no tiene prefijo `data:`).
  String get base64Payload {
    final comma = filePath.indexOf(',');
    return comma >= 0 ? filePath.substring(comma + 1) : filePath;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Evidence &&
          other.id == id &&
          other.type == type &&
          other.filePath == filePath;

  @override
  int get hashCode => Object.hash(id, type, filePath);
}
