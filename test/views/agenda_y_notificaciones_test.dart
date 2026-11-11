import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/models/cita.dart';
import 'package:modistapp/models/notificacion.dart';
import 'package:modistapp/services/notificaciones_service.dart';
import 'package:modistapp/shared/widgets/campana_notificaciones.dart';
import 'package:modistapp/views/tailor/agenda/cita_sheets.dart';

class _ServicioFalso extends NotificacionesService {
  _ServicioFalso();

  final controlador = StreamController<List<Notificacion>>();
  final leidas = <String>[];

  @override
  Stream<List<Notificacion>> escuchar() => controlador.stream;

  @override
  Future<void> marcarLeida(String id) async => leidas.add(id);
}

Notificacion _n(String id, {bool leida = false, String tipo = 'solicitud'}) => Notificacion(
      id: id,
      tipo: tipo,
      titulo: 'Nueva solicitud de Ana',
      cuerpo: 'Vestido de gala',
      leida: leida,
      fecha: DateTime.now(),
    );

void main() {
  test('lee una cita y una notificación de la base de datos', () {
    final cita = Cita.fromJson({
      'id': 'c1',
      'taller_id': 't1',
      'cliente_id': 'cl1',
      'tipo': 'prueba',
      'inicio': '2026-11-17T20:30:00Z',
      'duracion_min': 45,
      'estado': 'solicitada',
      'creada_por': 'cliente',
      'clientes': {'nombre_completo': 'Ana Gómez'},
      'talleres': {'name': 'Sastrería Lola'},
    });
    expect(cita.tipo, TipoCita.prueba);
    expect(cita.estado, EstadoCita.solicitada);
    expect(cita.creadaPorCliente, isTrue);
    expect(cita.activa, isTrue);
    expect(cita.fin.difference(cita.inicio).inMinutes, 45);
    expect(cita.clienteNombre, 'Ana Gómez');

    final n = Notificacion.fromJson({
      'id': 'n1',
      'tipo': 'cita',
      'titulo': '¡Cita confirmada!',
      'cuerpo': 'Prueba de prenda',
      'cita_id': 'c1',
      'leida': false,
      'created_at': '2026-11-10T15:00:00Z',
    });
    expect(n.citaId, 'c1');
    expect(n.icono, Icons.calendar_month_outlined);
  });

  test('textos de hora de la agenda', () {
    expect(textoHora(DateTime(2026, 11, 17, 8, 0)), '8:00 a. m.');
    expect(textoHora(DateTime(2026, 11, 17, 15, 30)), '3:30 p. m.');
    expect(textoHora(DateTime(2026, 11, 17, 0, 5)), '12:05 a. m.');
  });

  testWidgets('la campana cuenta las no leídas y avisa las nuevas en tiempo real', (tester) async {
    final servicio = _ServicioFalso();
    Notificacion? abierta;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar: AppBar(actions: [CampanaNotificaciones(servicio: servicio, onAbrir: (n) => abierta = n)]),
      ),
    ));

    // Las que ya estaban al abrir no se anuncian
    servicio.controlador.add([_n('1'), _n('2', leida: true)]);
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    // Llega una nueva: sube el contador y aparece el aviso
    servicio.controlador.add([_n('3', tipo: 'cita'), _n('1'), _n('2', leida: true)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('VER'), findsOneWidget);

    // Desde la lista de la campana: tocar la notificación la marca leída
    await tester.tap(find.byType(CampanaNotificaciones));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 8));
    expect(find.text('Notificaciones'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(ListView), matching: find.text('Nueva solicitud de Ana')).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(servicio.leidas, ['3']);
    expect(abierta?.id, '3');
    await servicio.controlador.close();
    await tester.pump(const Duration(seconds: 6));
  });
}
