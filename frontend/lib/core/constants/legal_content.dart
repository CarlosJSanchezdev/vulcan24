/// Datos de la entidad y textos legales del sitio.
///
/// ⚠️ PLANTILLAS: reemplaza los placeholders `[...]` con los datos reales de la
/// empresa y haz que un abogado revise los textos antes de publicar. El aviso de
/// que son plantillas también está documentado en `AGENTS.md`.
class LegalEntity {
  LegalEntity._();

  static const razonSocial = '[RAZÓN SOCIAL]';
  static const nit = '[NIT]';
  static const domicilio = '[DOMICILIO]';
  static const ciudad = '[CIUDAD]';
  static const email = '[EMAIL DE CONTACTO]';
  static const telefono = '[TELÉFONO]';
  static const dominio = 'https://roadassist.co';
  static const actualizado = 'Noviembre de 2026';
}

class LegalSection {
  final String title;
  final List<String> paragraphs;
  final List<String> bullets;

  const LegalSection({
    required this.title,
    this.paragraphs = const [],
    this.bullets = const [],
  });
}

class LegalDocument {
  final String title;
  final String updatedAt;
  final List<LegalSection> sections;

  const LegalDocument({
    required this.title,
    required this.updatedAt,
    required this.sections,
  });
}

/// Documentos legales del sitio, en español y para Colombia.
class LegalContent {
  LegalContent._();

  // ---------------------------------------------------------------------------
  // 1. Aviso legal
  // ---------------------------------------------------------------------------
  static const avisoLegal = LegalDocument(
    title: 'Aviso legal',
    updatedAt: LegalEntity.actualizado,
    sections: [
      LegalSection(
        title: '1. Identificación del titular',
        paragraphs: [
          'Este sitio web y la aplicación RoadAssist son operados por '
              '${LegalEntity.razonSocial}, con NIT ${LegalEntity.nit} y domicilio en '
              '${LegalEntity.domicilio}, ${LegalEntity.ciudad} (Colombia).',
          'Correo de contacto: ${LegalEntity.email}. Teléfono: ${LegalEntity.telefono}. '
              'Sitio web: ${LegalEntity.dominio}.',
        ],
      ),
      LegalSection(
        title: '2. Objeto del sitio',
        paragraphs: [
          'RoadAssist es una plataforma digital que conecta a personas que requieren '
              'asistencia vehicular (grúas, mecánicos, baterías, reparación de '
              'pinchazos y servicios similares) con técnicos independientes.',
          'La plataforma actúa como intermediaria tecnológica. El servicio material lo '
              'presta el técnico que el usuario acepta o que atiende la solicitud.',
        ],
      ),
      LegalSection(
        title: '3. Propiedad intelectual e industrial',
        paragraphs: [
          'La marca, el logotipo, los textos, las imágenes y el software de RoadAssist '
              'son titularidad de ${LegalEntity.razonSocial} o se usan con autorización.',
          'No se permite reproducir, distribuir ni modificar estos contenidos sin '
              'autorización previa y por escrito.',
        ],
      ),
      LegalSection(
        title: '4. Enlaces y servicios de terceros',
        paragraphs: [
          'El sitio puede enlazar o integrar servicios de terceros, como la pasarela '
              'de pagos Wompi y mapas basados en OpenStreetMap. Esos servicios se rigen '
              'por sus propias condiciones y políticas de privacidad.',
          'No nos hacemos responsables del contenido ni del funcionamiento de sitios '
              'de terceros.',
        ],
      ),
      LegalSection(
        title: '5. Limitación de responsabilidad',
        paragraphs: [
          'Se procura que la información y el servicio funcionen correctamente, pero no '
              'se garantiza la disponibilidad ininterrumpida ni la ausencia de errores.',
          'La responsabilidad por la prestación material del servicio corresponde al '
              'técnico que lo ejecuta, sin perjuicio de las obligaciones legales que '
              'correspondan a la plataforma.',
        ],
      ),
      LegalSection(
        title: '6. Legislación aplicable y jurisdicción',
        paragraphs: [
          'Este aviso se rige por la legislación de la República de Colombia.',
          'Cualquier controversia se someterá a los jueces y tribunales competentes de '
              '${LegalEntity.ciudad}, salvo norma imperativa en contrario.',
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------------------
  // 2. Política de privacidad
  // ---------------------------------------------------------------------------
  static const privacidad = LegalDocument(
    title: 'Política de privacidad',
    updatedAt: LegalEntity.actualizado,
    sections: [
      LegalSection(
        title: '1. Responsable del tratamiento',
        paragraphs: [
          '${LegalEntity.razonSocial}, NIT ${LegalEntity.nit}, con domicilio en '
              '${LegalEntity.domicilio}, ${LegalEntity.ciudad}, es el responsable del '
              'tratamiento de los datos personales que recoge a través de RoadAssist.',
          'Canal de atención: ${LegalEntity.email}.',
        ],
      ),
      LegalSection(
        title: '2. Datos personales que tratamos',
        paragraphs: [
          'Tratamos únicamente los datos necesarios para operar el servicio:',
        ],
        bullets: [
          'Identificación y contacto: nombre, correo electrónico, teléfono, documento y '
              'dirección (dirección es opcional).',
          'Vehículos: placa, marca, modelo y año.',
          'Solicitudes: ubicación (latitud y longitud), notas, estado y fechas del servicio.',
          'Evidencias del servicio: fotografías del antes y el después.',
          'Pagos: pasarela utilizada, enlace de pago e identificador de la transacción. '
              'No almacenamos datos de tarjetas; los procesa Wompi.',
          'Notificaciones: token del dispositivo (FCM) para enviar avisos.',
          'Sesión: token de autenticación (JWT) en el almacenamiento del navegador o del '
              'dispositivo.',
        ],
      ),
      LegalSection(
        title: '3. Finalidades del tratamiento',
        bullets: [
          'Crear y administrar la cuenta y autenticar el acceso.',
          'Gestionar vehículos y solicitudes de asistencia.',
          'Asignar técnicos, permitir el seguimiento y registrar las evidencias del servicio.',
          'Procesar pagos y emitir los comprobantes correspondientes.',
          'Enviar notificaciones relacionadas con el servicio.',
          'Atender solicitudes, reclamos y el ejercicio de derechos.',
          'Cumplir obligaciones legales y prevenir fraudes o usos indebidos.',
        ],
      ),
      LegalSection(
        title: '4. Autorización y base legal',
        paragraphs: [
          'Al registrarte y usar la plataforma autorizas el tratamiento de tus datos para '
              'las finalidades descritas. Puedes revocar la autorización cuando no exista '
              'un deber legal o contractual que lo impida.',
          'El tratamiento se realiza conforme a la Ley 1581 de 2012 y al Decreto 1377 de '
              '2013.',
        ],
      ),
      LegalSection(
        title: '5. Encargados y transferencias',
        paragraphs: [
          'Para operar el servicio compartimos datos con encargados que los tratan por '
              'nuestra cuenta: proveedor de hosting y base de datos, pasarela de pagos '
              'Wompi (pagos) y Firebase/FCM (notificaciones push).',
          'Los mapas usan tiles de OpenStreetMap, que reciben la dirección IP del '
              'dispositivo al cargar las imágenes del mapa. No vendemos datos personales.',
          'Algunos proveedores pueden almacenar datos fuera de Colombia; en esos casos se '
              'exigen garantías razonables de protección.',
        ],
      ),
      LegalSection(
        title: '6. Tiempo de conservación',
        paragraphs: [
          'Conservamos los datos mientras la cuenta esté activa y durante el tiempo '
              'necesario para cumplir obligaciones legales, contables o para atender '
              'reclamos. Después se eliminan o anonimizan de forma segura.',
        ],
      ),
      LegalSection(
        title: '7. Derechos del titular',
        paragraphs: [
          'Como titular de los datos puedes ejercer los siguientes derechos:',
        ],
        bullets: [
          'Conocer, actualizar y rectificar tus datos personales.',
          'Solicitar prueba de la autorización otorgada.',
          'Ser informado sobre el uso que se da a tus datos.',
          'Presentar quejas ante la Superintendencia de Industria y Comercio (SIC).',
          'Revocar la autorización y solicitar la supresión de los datos, cuando proceda.',
          'Acceder de forma gratuita a tus datos personales.',
        ],
      ),
      LegalSection(
        title: '8. Cómo ejercer tus derechos',
        paragraphs: [
          'Escribe a ${LegalEntity.email} indicando tu nombre, el derecho que deseas '
              'ejercer y los datos de contacto. Responderemos en los plazos previstos por '
              'la ley (consulta: 10 días hábiles; reclamo: 15 días hábiles, prorrogables).',
        ],
      ),
      LegalSection(
        title: '9. Medidas de seguridad',
        paragraphs: [
          'Aplicamos medidas técnicas y organizativas razonables: autenticación con token, '
              'control de acceso por roles, cifrado en tránsito en producción y '
              'almacenamiento seguro de credenciales.',
        ],
      ),
      LegalSection(
        title: '10. Cookies y almacenamiento local',
        paragraphs: [
          'Usamos almacenamiento local para mantener tu sesión y tus preferencias. Los '
              'detalles están en el Aviso de cookies.',
        ],
      ),
      LegalSection(
        title: '11. Menores de edad',
        paragraphs: [
          'El servicio está dirigido a personas mayores de edad. No recogemos '
              'conscientemente datos de menores; si detectamos un caso, procederemos a '
              'eliminarlos.',
        ],
      ),
      LegalSection(
        title: '12. Vigencia y cambios',
        paragraphs: [
          'Esta política puede actualizarse. Publicaremos la versión vigente en esta '
              'página con su fecha de actualización.',
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------------------
  // 3. Aviso de cookies
  // ---------------------------------------------------------------------------
  static const cookies = LegalDocument(
    title: 'Aviso de cookies',
    updatedAt: LegalEntity.actualizado,
    sections: [
      LegalSection(
        title: '1. Qué son las cookies y el almacenamiento local',
        paragraphs: [
          'Las cookies son pequeños archivos que un sitio guarda en tu navegador. El '
              'almacenamiento local (localStorage) cumple una función similar y es lo que '
              'usa RoadAssist en la versión web.',
        ],
      ),
      LegalSection(
        title: '2. Qué almacenamos',
        bullets: [
          'Sesión (estrictamente necesario): token JWT para mantener tu sesión iniciada.',
          'Preferencias del sitio: tu elección sobre este aviso de cookies.',
          'Analítica (opcional): solo si aceptas, datos agregados de uso para mejorar el '
              'servicio.',
        ],
      ),
      LegalSection(
        title: '3. Almacenamiento estrictamente necesario',
        paragraphs: [
          'El token de sesión es imprescindible para autenticarte y no puede desactivarse '
              'sin cerrar la sesión. No se usa para publicidad ni para elaborar perfiles.',
        ],
      ),
      LegalSection(
        title: '4. Analítica y consentimiento',
        paragraphs: [
          'La analítica es opcional y solo se activa si pulsas "Aceptar" en el aviso. Si '
              'pulsas "Rechazar", no se cargan herramientas de medición.',
          'Puedes cambiar tu elección en cualquier momento desde esta página.',
        ],
      ),
      LegalSection(
        title: '5. Cómo aceptar, rechazar o cambiar',
        paragraphs: [
          'El aviso aparece en tu primera visita. Tu elección queda guardada en el '
              'almacenamiento local del navegador. Para cambiarla, borra los datos del '
              'sitio o usa el botón disponible al final de esta página.',
        ],
      ),
      LegalSection(
        title: '6. Recursos de terceros',
        paragraphs: [
          'El mapa del servicio carga imágenes desde OpenStreetMap, que recibe la '
              'dirección IP del dispositivo. La pasarela de pagos Wompi se abre en su '
              'propio dominio y se rige por sus políticas.',
        ],
      ),
      LegalSection(
        title: '7. Más información',
        paragraphs: [
          'Para dudas sobre este aviso puedes escribir a ${LegalEntity.email}.',
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------------------
  // 4. Términos y condiciones
  // ---------------------------------------------------------------------------
  static const terminos = LegalDocument(
    title: 'Términos y condiciones',
    updatedAt: LegalEntity.actualizado,
    sections: [
      LegalSection(
        title: '1. Aceptación',
        paragraphs: [
          'Al registrarte y usar RoadAssist aceptas estos términos y la Política de '
              'privacidad. Si no estás de acuerdo, no uses el servicio.',
        ],
      ),
      LegalSection(
        title: '2. Objeto y rol de la plataforma',
        paragraphs: [
          'RoadAssist conecta usuarios que necesitan asistencia vehicular con técnicos '
              'independientes. La plataforma es un canal tecnológico de intermediación: no '
              'presta directamente la asistencia mecánica ni la grúa.',
          'La disponibilidad y la calidad del servicio dependen del técnico asignado.',
        ],
      ),
      LegalSection(
        title: '3. Registro y cuenta',
        paragraphs: [
          'Debes proporcionar información veraz y mantenerla actualizada. Eres '
              'responsable de la confidencialidad de tu contraseña y del uso de tu cuenta.',
        ],
      ),
      LegalSection(
        title: '4. Uso aceptable',
        bullets: [
          'No usar la plataforma para fines ilícitos o fraudulentos.',
          'No suplantar a otras personas ni publicar contenido ofensivo.',
          'No interferir con el funcionamiento del servicio ni intentar acceder a cuentas '
              'ajenas.',
        ],
      ),
      LegalSection(
        title: '5. Precios y pagos',
        paragraphs: [
          'Los precios se calculan con las tarifas vigentes (base, distancia, tiempo y '
              'recargos nocturnos o de fin de semana) y se muestran antes de confirmar.',
          'Los pagos se procesan a través de la pasarela Wompi. No almacenamos datos de '
              'tarjetas.',
        ],
      ),
      LegalSection(
        title: '6. Técnicos y prestación del servicio',
        paragraphs: [
          'Los técnicos son profesionales independientes. Aceptan las solicitudes que '
              'pueden atender según su disponibilidad y ubicación.',
          'El usuario puede calificar el servicio al finalizarlo.',
        ],
      ),
      LegalSection(
        title: '7. Cancelaciones',
        paragraphs: [
          'Puedes cancelar una solicitud mientras no haya finalizado. Las condiciones de '
              'cobro por desplazamiento, si aplican, se informan en la app.',
        ],
      ),
      LegalSection(
        title: '8. Responsabilidad',
        paragraphs: [
          'La plataforma responde por el funcionamiento razonable del servicio digital. '
              'La responsabilidad por daños derivados de la asistencia material corresponde '
              'al técnico que la presta, sin perjuicio de las obligaciones legales de '
              'RoadAssist frente al consumidor (Ley 1480 de 2011).',
        ],
      ),
      LegalSection(
        title: '9. Propiedad intelectual',
        paragraphs: [
          'La marca y los contenidos de RoadAssist están protegidos. No se permite su uso '
              'sin autorización.',
        ],
      ),
      LegalSection(
        title: '10. Modificaciones',
        paragraphs: [
          'Podemos actualizar estos términos. La versión vigente se publicará en esta '
              'página con su fecha de actualización.',
        ],
      ),
      LegalSection(
        title: '11. Ley aplicable',
        paragraphs: [
          'Estos términos se rigen por la legislación colombiana. Cualquier controversia '
              'se someterá a los jueces competentes de ${LegalEntity.ciudad}, salvo norma '
              'imperativa en contrario.',
        ],
      ),
    ],
  );
}
