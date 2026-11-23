/// Conversación entre un taller y uno de sus clientes (tabla conversaciones).
class Conversacion {
  final String id;
  final String tallerId;
  final String clienteId;
  final String? ultimoMensaje;
  final DateTime? ultimoMensajeAt;
  final int noLeidosTaller;
  final int noLeidosCliente;
  final DateTime createdAt;

  /// Momento en que el taller eliminó el chat de su lista (solo para él).
  final DateTime? borradoTallerAt;

  /// Momento en que el cliente eliminó el chat de su lista (solo para él).
  final DateTime? borradoClienteAt;

  const Conversacion({
    required this.id,
    required this.tallerId,
    required this.clienteId,
    this.ultimoMensaje,
    this.ultimoMensajeAt,
    this.noLeidosTaller = 0,
    this.noLeidosCliente = 0,
    required this.createdAt,
    this.borradoTallerAt,
    this.borradoClienteAt,
  });

  /// Creates a [Conversacion] from a Supabase JSON row.
  factory Conversacion.fromJson(Map<String, dynamic> json) {
    final ultimoAt = json['ultimo_mensaje_at'] as String?;
    DateTime? fecha(String clave) {
      final valor = json[clave] as String?;
      return valor == null ? null : DateTime.parse(valor).toLocal();
    }
    return Conversacion(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      clienteId: json['cliente_id'] as String,
      ultimoMensaje: json['ultimo_mensaje'] as String?,
      ultimoMensajeAt: ultimoAt == null ? null : DateTime.parse(ultimoAt).toLocal(),
      noLeidosTaller: json['no_leidos_taller'] as int? ?? 0,
      noLeidosCliente: json['no_leidos_cliente'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      borradoTallerAt: fecha('borrado_taller_at'),
      borradoClienteAt: fecha('borrado_cliente_at'),
    );
  }

  /// Fecha para ordenar: el último mensaje o, si no hay, la creación.
  DateTime get actividad => ultimoMensajeAt ?? createdAt;

  /// Mensajes sin leer para quien mira: el taller o el cliente.
  int noLeidosPara({required bool soyTaller}) =>
      soyTaller ? noLeidosTaller : noLeidosCliente;

  /// Desde cuándo ve los mensajes quien mira: null si nunca eliminó el
  /// chat; si lo eliminó, solo ve los mensajes posteriores.
  DateTime? borradoPara({required bool soyTaller}) =>
      soyTaller ? borradoTallerAt : borradoClienteAt;

  /// ¿Aparece en la lista de quien mira? Un chat eliminado solo para mí
  /// vuelve a aparecer cuando llega un mensaje nuevo.
  bool visiblePara({required bool soyTaller}) {
    final borrado = borradoPara(soyTaller: soyTaller);
    if (borrado == null) return true;
    final ultimo = ultimoMensajeAt;
    return ultimo != null && ultimo.isAfter(borrado);
  }

  /// ¿Debe mostrarse este mensaje a quien mira?
  bool muestraMensaje(Mensaje mensaje, {required bool soyTaller}) {
    final borrado = borradoPara(soyTaller: soyTaller);
    return borrado == null || mensaje.createdAt.isAfter(borrado);
  }
}

/// Mensaje de una conversación (tabla mensajes).
class Mensaje {
  final String id;
  final String conversacionId;
  final String? autorId;

  /// true si lo escribió el personal del taller (lo decide el servidor).
  final bool deTaller;
  final String contenido;

  /// Foto adjunta (bucket chat_fotos), o null si es solo texto.
  final String? imagenUrl;

  /// Claves de medidas que el taller le pide al cliente, o null.
  final List<String>? medidasPedidas;

  /// Copia de una ficha que el cliente le envió al taller, o null.
  final MedidasEnviadas? medidasEnviadas;

  /// Su autor lo eliminó para todos: ya no tiene texto, foto ni medidas.
  final bool eliminado;
  final DateTime createdAt;

  /// Texto que acompaña a las fotos enviadas sin descripción.
  static const textoFoto = '📷 Foto';

  const Mensaje({
    required this.id,
    required this.conversacionId,
    this.autorId,
    required this.deTaller,
    required this.contenido,
    this.imagenUrl,
    this.medidasPedidas,
    this.medidasEnviadas,
    this.eliminado = false,
    required this.createdAt,
  });

  /// Creates a [Mensaje] from a Supabase JSON row.
  factory Mensaje.fromJson(Map<String, dynamic> json) {
    return Mensaje(
      id: json['id'] as String,
      conversacionId: json['conversacion_id'] as String,
      autorId: json['autor_id'] as String?,
      deTaller: json['de_taller'] as bool,
      contenido: json['contenido'] as String,
      imagenUrl: json['imagen_url'] as String?,
      medidasPedidas: (json['medidas_pedidas'] as List?)?.map((e) => e.toString()).toList(),
      medidasEnviadas: json['medidas_enviadas'] is Map<String, dynamic>
          ? MedidasEnviadas.fromJson(json['medidas_enviadas'] as Map<String, dynamic>)
          : null,
      eliminado: json['eliminado'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  /// Texto visible: vacío si es una foto sin descripción.
  String get texto => imagenUrl != null && contenido == textoFoto ? '' : contenido;
}

/// Medidas que el cliente envía por el chat: una copia de su ficha en el
/// momento de enviarla (si después la cambia, el mensaje no cambia).
class MedidasEnviadas {
  final String? fichaId;
  final String nombre;
  final String genero;

  /// {clave: valor} solo con las medidas que tienen valor.
  final Map<String, String> datos;

  const MedidasEnviadas({
    this.fichaId,
    required this.nombre,
    required this.genero,
    required this.datos,
  });

  factory MedidasEnviadas.fromJson(Map<String, dynamic> json) {
    final datos = json['datos'] as Map<String, dynamic>? ?? const {};
    return MedidasEnviadas(
      fichaId: json['ficha_id'] as String?,
      nombre: json['nombre'] as String? ?? 'Medidas',
      genero: json['genero'] as String? ?? 'dama',
      datos: {for (final e in datos.entries) e.key: '${e.value}'},
    );
  }

  Map<String, dynamic> toJson() => {
        'ficha_id': ?fichaId,
        'nombre': nombre,
        'genero': genero,
        'datos': datos,
      };
}
