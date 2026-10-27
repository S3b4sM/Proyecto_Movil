import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../widgets/order_detail_sheet.dart';

enum TipoMensaje { texto, imagen, medidas, cita, propuestaCita }

/// Mensaje de una conversación entre el cliente y un taller.
class ChatMessage {
  final String id;
  final bool deMi;
  final TipoMensaje tipo;
  final String texto;
  final DateTime fecha;
  bool leido;

  /// Foto adjunta (tipo imagen)
  final Uint8List? imagen;

  /// Ficha de medidas compartida (tipo medidas)
  final String? medidasNombre;
  final Map<String, String>? medidas;

  /// Fecha de la cita (tipo cita)
  final DateTime? cita;

  /// Horarios propuestos por el taller y el elegido por el cliente (tipo propuestaCita)
  final List<DateTime>? opciones;
  DateTime? opcionElegida;

  ChatMessage({
    required this.deMi,
    required this.fecha,
    this.tipo = TipoMensaje.texto,
    this.texto = '',
    this.leido = false,
    this.imagen,
    this.medidasNombre,
    this.medidas,
    this.cita,
    this.opciones,
    this.opcionElegida,
  }) : id = '${fecha.microsecondsSinceEpoch}-${_contador++}';

  static int _contador = 0;

  /// Texto corto para la vista previa en la lista de conversaciones
  String get vistaPrevia {
    switch (tipo) {
      case TipoMensaje.imagen:
        return texto.isNotEmpty ? '📷 $texto' : '📷 Foto';
      case TipoMensaje.medidas:
        return '📏 Medidas: ${medidasNombre ?? 'Ficha'}';
      case TipoMensaje.cita:
        return '📅 Cita: ${ChatFormat.fechaCorta(cita!)} · ${ChatFormat.hora(cita!)}';
      case TipoMensaje.propuestaCita:
        return '📅 $texto';
      case TipoMensaje.texto:
        return texto;
    }
  }
}

/// Conversación con un taller, opcionalmente vinculada a un pedido.
class Conversacion {
  final String id;
  final String taller;
  final String especialidad;
  bool enLinea;
  bool escribiendo = false;
  bool fijada;
  final Map<String, dynamic>? pedido;
  final List<ChatMessage> mensajes;

  Conversacion({
    required this.id,
    required this.taller,
    required this.especialidad,
    required this.mensajes,
    this.enLinea = false,
    this.fijada = false,
    this.pedido,
  });

  ChatMessage? get ultimo => mensajes.isEmpty ? null : mensajes.last;

  int get noLeidos => mensajes.where((m) => !m.deMi && !m.leido).length;
}

/// Avatar circular con las iniciales del taller y punto de "en línea".
class TallerAvatar extends StatelessWidget {
  final String nombre;
  final double size;
  final bool enLinea;

  const TallerAvatar({
    super.key,
    required this.nombre,
    this.size = 52,
    this.enLinea = false,
  });

  static String iniciales(String nombre) {
    const omitir = ['el', 'la', 'de', 'del', 'los', 'las', 'y'];
    final palabras = nombre
        .split(' ')
        .where((p) => p.isNotEmpty && p[0].toUpperCase() != p[0].toLowerCase())
        .where((p) => !omitir.contains(p.toLowerCase()))
        .toList();
    if (palabras.isEmpty) {
      return nombre.isNotEmpty ? nombre[0].toUpperCase() : '?';
    }
    if (palabras.length == 1) return palabras.first[0].toUpperCase();
    return (palabras[0][0] + palabras[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.lightGreen,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.primaryGreen.withValues(alpha: 0.15),
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              iniciales(nombre),
              style: TextStyle(
                fontFamily: 'Georgia',
                color: AppColors.primaryGreen,
                fontWeight: FontWeight.bold,
                fontSize: size * 0.34,
              ),
            ),
          ),
        ),
        if (enLinea)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * 0.26,
              height: size * 0.26,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Formatos de fecha/hora usados en el chat.
class ChatFormat {
  ChatFormat._();

  static const List<String> _dias = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];
  static const List<String> _diasLargos = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  static String hora(DateTime f) =>
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

  static String fechaCorta(DateTime f) =>
      '${_dias[f.weekday - 1]} ${f.day} ${OrderUtils.meses[f.month - 1]}';

  static int _diasDesde(DateTime f) {
    final hoy = DateTime.now();
    return DateTime(
      hoy.year,
      hoy.month,
      hoy.day,
    ).difference(DateTime(f.year, f.month, f.day)).inDays;
  }

  /// Hora para la lista: "10:45", "Ayer", "Lunes" o "18 Oct"
  static String lista(DateTime f) {
    final dias = _diasDesde(f);
    if (dias <= 0) return hora(f);
    if (dias == 1) return 'Ayer';
    if (dias < 7) return _diasLargos[f.weekday - 1];
    return '${f.day} ${OrderUtils.meses[f.month - 1]}';
  }

  /// Separador de día dentro de la conversación
  static String separador(DateTime f) {
    final dias = _diasDesde(f);
    if (dias <= 0) return 'Hoy';
    if (dias == 1) return 'Ayer';
    return '${_diasLargos[f.weekday - 1]} ${f.day} ${OrderUtils.meses[f.month - 1]}';
  }

  static bool mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Almacén en memoria de las conversaciones del cliente.
///
/// Mantiene el estado entre pantallas y simula las respuestas del taller.
/// Es el punto de integración para reemplazar los datos de prueba por
/// una tabla de mensajes en Supabase con Realtime.
class ChatStore extends ChangeNotifier {
  ChatStore._() {
    _cargarDatosDePrueba();
  }

  static final ChatStore instance = ChatStore._();

  final List<Conversacion> _conversaciones = [];

  /// Conversaciones ordenadas: fijadas primero y luego por último mensaje
  List<Conversacion> get conversaciones {
    final lista = List<Conversacion>.from(_conversaciones);
    lista.sort((a, b) {
      if (a.fijada != b.fijada) return a.fijada ? -1 : 1;
      final fa = a.ultimo?.fecha ?? DateTime(2000);
      final fb = b.ultimo?.fecha ?? DateTime(2000);
      return fb.compareTo(fa);
    });
    return lista;
  }

  int get totalNoLeidos => _conversaciones.fold(0, (s, c) => s + c.noLeidos);

  Conversacion porId(String id) =>
      _conversaciones.firstWhere((c) => c.id == id);

  void marcarLeida(Conversacion c) {
    var cambio = false;
    for (final m in c.mensajes) {
      if (!m.deMi && !m.leido) {
        m.leido = true;
        cambio = true;
      }
    }
    if (cambio) notifyListeners();
  }

  void marcarNoLeida(Conversacion c) {
    final ultimoDelTaller = c.mensajes.lastWhere(
      (m) => !m.deMi,
      orElse: () => c.mensajes.last,
    );
    if (!ultimoDelTaller.deMi) {
      ultimoDelTaller.leido = false;
      notifyListeners();
    }
  }

  void alternarFijada(Conversacion c) {
    c.fijada = !c.fijada;
    notifyListeners();
  }

  void enviar(Conversacion c, ChatMessage mensaje) {
    c.mensajes.add(mensaje);
    notifyListeners();
    _simularRespuesta(c, mensaje);
  }

  /// El cliente elige uno de los horarios propuestos por el taller
  void elegirHorario(Conversacion c, ChatMessage propuesta, DateTime horario) {
    propuesta.opcionElegida = horario;
    enviar(
      c,
      ChatMessage(
        deMi: true,
        fecha: DateTime.now(),
        tipo: TipoMensaje.cita,
        cita: horario,
        texto: 'Confirmo mi cita',
      ),
    );
  }

  // ==========================================
  // RESPUESTAS SIMULADAS DEL TALLER
  // ==========================================

  void _simularRespuesta(Conversacion c, ChatMessage enviado) {
    Timer(const Duration(milliseconds: 900), () {
      // El taller lee el mensaje
      for (final m in c.mensajes) {
        if (m.deMi) m.leido = true;
      }
      c.enLinea = true;
      c.escribiendo = true;
      notifyListeners();

      Timer(const Duration(milliseconds: 1800), () {
        c.escribiendo = false;
        c.mensajes.add(
          ChatMessage(
            deMi: false,
            fecha: DateTime.now(),
            texto: _respuestaPara(c, enviado),
          ),
        );
        notifyListeners();
      });
    });
  }

  String _respuestaPara(Conversacion c, ChatMessage m) {
    final pedido = c.pedido;
    switch (m.tipo) {
      case TipoMensaje.imagen:
        return '¡Gracias por la foto! Nos sirve mucho como referencia. La revisamos y te comentamos.';
      case TipoMensaje.medidas:
        return 'Recibimos tu ficha "${m.medidasNombre}". La vamos a usar para el corte. ✂️';
      case TipoMensaje.cita:
        return '¡Listo! Te esperamos el ${ChatFormat.fechaCorta(m.cita!)} a las ${ChatFormat.hora(m.cita!)}.';
      case TipoMensaje.propuestaCita:
      case TipoMensaje.texto:
        break;
    }

    final t = m.texto.toLowerCase();
    if (t.contains('gracias')) {
      return '¡Con mucho gusto! Cualquier cosa aquí estamos. 🙌';
    }
    if (pedido != null &&
        (t.contains('pedido') ||
            t.contains('cómo va') ||
            t.contains('como va'))) {
      return 'Tu ${pedido['prenda']} va en la etapa "${pedido['estado']}". '
          'Vamos al ${(OrderUtils.progreso(pedido['estado'] as String) * 100).round()}% del proceso.';
    }
    if (pedido != null &&
        (t.contains('recoger') ||
            t.contains('entrega') ||
            t.contains('cuándo') ||
            t.contains('cuando'))) {
      final fecha = pedido['fechaEntrega'] as DateTime;
      return 'La entrega está prevista para el ${OrderUtils.formatearFecha(fecha)}. Te avisamos por aquí apenas esté lista.';
    }
    if (t.contains('precio') ||
        t.contains('costo') ||
        t.contains('cuánto') ||
        t.contains('cuanto')) {
      return pedido != null
          ? 'El valor de tu pedido es ${pedido['costo']}. Puedes abonar el 50% y el resto al recibir.'
          : 'Con gusto te cotizamos. ¿Nos envías una foto de referencia de la prenda?';
    }
    return 'Recibido 👍 Te respondemos en un momento.';
  }

  // ==========================================
  // DATOS DE PRUEBA
  // ==========================================

  void _cargarDatosDePrueba() {
    final ahora = DateTime.now();
    DateTime hace({int dias = 0, int horas = 0, int minutos = 0}) =>
        ahora.subtract(Duration(days: dias, hours: horas, minutes: minutos));
    DateTime proximo(int dias, int hora) {
      final d = ahora.add(Duration(days: dias));
      return DateTime(d.year, d.month, d.day, hora);
    }

    _conversaciones.addAll([
      Conversacion(
        id: 'don-manuel',
        taller: 'El Taller de Don Manuel',
        especialidad: 'Alta Sastrería',
        enLinea: true,
        fijada: true,
        pedido: {
          'id': 'PED-1029',
          'prenda': 'Camisa de Lino Blanco',
          'tipo': 'Camisería a Medida',
          'taller': 'El Taller de Don Manuel',
          'fechaEntrega': DateTime(2026, 11, 2),
          'costo': '\$ 130.000',
          'estado': 'En Proceso',
          'icono': Icons.dry_cleaning_outlined,
        },
        mensajes: [
          ChatMessage(
            deMi: true,
            leido: true,
            fecha: hace(dias: 1, horas: 3),
            texto: 'Buenas, Don Manuel. ¿Cómo va mi camisa de lino?',
          ),
          ChatMessage(
            deMi: false,
            leido: true,
            fecha: hace(dias: 1, horas: 2),
            texto: 'Muy bien, ya tenemos la tela cortada. Mañana empezamos a coser.',
          ),
          ChatMessage(
            deMi: false,
            fecha: hace(minutos: 40),
            texto: 'Tu camisa ya está lista para la primera prueba de medidas.',
          ),
          ChatMessage(
            deMi: false,
            fecha: hace(minutos: 39),
            tipo: TipoMensaje.propuestaCita,
            texto: '¿Cuándo puedes venir a la prueba?',
            opciones: [proximo(1, 10), proximo(2, 15), proximo(3, 11)],
          ),
        ],
      ),
      Conversacion(
        id: 'la-elegancia',
        taller: 'Sastrería La Elegancia',
        especialidad: 'Trajes a Medida',
        pedido: {
          'id': 'PED-1024',
          'prenda': 'Traje Azul Marino',
          'tipo': 'Alta Sastrería (2 piezas)',
          'taller': 'Sastrería La Elegancia',
          'fechaEntrega': DateTime(2026, 10, 28),
          'costo': '\$ 420.000',
          'estado': 'En Confección',
          'icono': Icons.checkroom_outlined,
        },
        mensajes: [
          ChatMessage(
            deMi: true,
            leido: true,
            fecha: hace(horas: 2, minutos: 10),
            texto: '¿Pueden alargar la manga del saco un centímetro?',
          ),
          ChatMessage(
            deMi: false,
            leido: true,
            fecha: hace(horas: 1, minutos: 30),
            texto: 'Perfecto, hemos registrado los ajustes en el largo de la manga.',
          ),
        ],
      ),
      Conversacion(
        id: 'modas-camila',
        taller: 'Sastrería & Modas Camila',
        especialidad: 'Vestidos y Entalles',
        enLinea: true,
        pedido: {
          'id': 'PED-1033',
          'prenda': 'Ajuste de Vestido de Gala',
          'tipo': 'Entalle y Bastas',
          'taller': 'Sastrería & Modas Camila',
          'fechaEntrega': DateTime(2026, 11, 5),
          'costo': '\$ 65.000',
          'estado': 'Pendiente',
          'icono': Icons.straighten_outlined,
        },
        mensajes: [
          ChatMessage(
            deMi: false,
            leido: true,
            fecha: hace(dias: 1, horas: 5),
            texto: 'Hola, recibimos tu pedido del vestido de gala.',
          ),
          ChatMessage(
            deMi: true,
            leido: true,
            fecha: hace(dias: 1, horas: 4),
            texto: 'Hola Camila, ¿recibieron la tela de satén para el vestido?',
          ),
        ],
      ),
      Conversacion(
        id: 'paris',
        taller: 'Confecciones & Sastrería París',
        especialidad: 'Camisería Fina',
        mensajes: [
          ChatMessage(
            deMi: true,
            leido: true,
            fecha: hace(dias: 4, horas: 2),
            texto: 'Ya hice el abono por transferencia.',
          ),
          ChatMessage(
            deMi: false,
            leido: true,
            fecha: hace(dias: 4, horas: 1),
            texto: 'El abono del 50% quedó registrado en el sistema. ¡Gracias!',
          ),
        ],
      ),
      Conversacion(
        id: 'el-diamante',
        taller: 'Arreglos Rápidos El Diamante',
        especialidad: 'Ajustes Rápidos',
        mensajes: [
          ChatMessage(
            deMi: false,
            leido: true,
            fecha: hace(dias: 8),
            texto:
                'Tus 2 pantalones ya están planchados y listos para entrega.',
          ),
        ],
      ),
    ]);
  }
}
