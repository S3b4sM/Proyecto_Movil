import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/controllers/chat_controller.dart';
import 'package:modistapp/controllers/chat_list_controller.dart';
import 'package:modistapp/controllers/client_chat_list_controller.dart';
import 'package:modistapp/core/formatos.dart';
import 'package:modistapp/models/cliente.dart';
import 'package:modistapp/models/conversacion.dart';
import 'package:modistapp/models/usuario.dart';
import 'package:modistapp/services/chat_service.dart';
import 'package:modistapp/services/cliente_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _clienteFalso = SupabaseClient('http://localhost', 'test-key');
final _hoy = DateTime(2026, 10, 27, 10);

Conversacion _conv(String id, String clienteId, {int noLeidos = 0, int horasAtras = 0}) =>
    Conversacion(
      id: id,
      tallerId: 't1',
      clienteId: clienteId,
      ultimoMensaje: 'hola',
      ultimoMensajeAt: _hoy.subtract(Duration(hours: horasAtras)),
      noLeidosTaller: noLeidos,
      createdAt: _hoy.subtract(const Duration(days: 3)),
    );

Mensaje _msg(String id, {required bool deTaller}) => Mensaje(
      id: id,
      conversacionId: 'cv1',
      deTaller: deTaller,
      contenido: 'texto $id',
      createdAt: _hoy,
    );

class _ChatServiceFalso extends ChatService {
  _ChatServiceFalso() : super(client: _clienteFalso);

  final conversaciones = StreamController<List<Conversacion>>();
  final mensajes = StreamController<List<Mensaje>>();
  final enviados = <String>[];
  int marcadas = 0;
  Object? errorEnvio;

  @override
  Stream<List<Conversacion>> escucharConversaciones(String tallerId) =>
      conversaciones.stream;

  List<String>? idsEscuchados;

  @override
  Stream<List<Conversacion>> escucharConversacionesDeClientes(
    List<String> clienteIds,
  ) {
    idsEscuchados = clienteIds;
    return conversaciones.stream;
  }

  @override
  Stream<List<Mensaje>> escucharMensajes(String conversacionId) =>
      mensajes.stream;

  @override
  Future<void> enviarMensaje({
    required String conversacionId,
    required String tallerId,
    required String contenido,
  }) async {
    if (errorEnvio != null) throw errorEnvio!;
    enviados.add(contenido);
  }

  @override
  Future<void> marcarLeida(String conversacionId) async => marcadas++;

  @override
  Future<Conversacion> obtenerOCrearConversacion({
    required String tallerId,
    required String clienteId,
  }) async =>
      _conv('nueva', clienteId);

  @override
  Future<void> eliminarConversacion(String conversacionId) async {}

  final eliminadasParaMi = <String>[];

  @override
  Future<void> eliminarConversacionParaMi(String conversacionId) async =>
      eliminadasParaMi.add(conversacionId);
}

class _ClienteServiceFalso extends ClienteService {
  _ClienteServiceFalso() : super(client: _clienteFalso);

  List<Cliente> clientes = const [
    Cliente(id: 'c1', tallerId: 't1', nombreCompleto: 'Carla Ruiz'),
    Cliente(id: 'c2', tallerId: 't1', nombreCompleto: 'Andrés Gómez'),
  ];
  int llamadas = 0;

  // Registros del cliente que mira, uno por taller
  List<Cliente> misRegistros = const [
    Cliente(id: 'r1', tallerId: 'tA', nombreCompleto: 'Yo', perfilId: 'u', tallerNombre: 'Sastrería Elegance'),
    Cliente(id: 'r2', tallerId: 'tB', nombreCompleto: 'Yo', perfilId: 'u', tallerNombre: 'Arreglos Diamante'),
  ];

  @override
  Future<List<Cliente>> obtenerMisRegistros() async => misRegistros;

  @override
  Future<List<Cliente>> obtenerClientes(String tallerId) async {
    llamadas++;
    return clientes;
  }
}

Future<void> _pausa() => Future<void>.delayed(Duration.zero);

void main() {
  group('ChatListController', () {
    test('lista en tiempo real, ordena por actividad y suma no leídos',
        () async {
      final chat = _ChatServiceFalso();
      final c = ChatListController(
        tallerId: 't1',
        rol: AppRole.admin,
        chatService: chat,
        clienteService: _ClienteServiceFalso(),
      );
      await c.iniciar();
      chat.conversaciones.add([
        _conv('a', 'c1', noLeidos: 2, horasAtras: 5),
        _conv('b', 'c2', noLeidos: 1, horasAtras: 1),
      ]);
      await _pausa();

      expect(c.cargando, isFalse);
      expect(c.visibles.map((v) => v.id), ['b', 'a']);
      expect(c.totalNoLeidos, 3);
      expect(c.clienteDe(c.visibles.first)?.nombreCompleto, 'Andrés Gómez');

      c.buscar('carla');
      expect(c.visibles.single.id, 'a');
    });

    test('recarga clientes si llega una conversación de un cliente nuevo',
        () async {
      final chat = _ChatServiceFalso();
      final clientes = _ClienteServiceFalso();
      final c = ChatListController(
        tallerId: 't1',
        rol: AppRole.tailor,
        chatService: chat,
        clienteService: clientes,
      );
      await c.iniciar();
      clientes.clientes = [
        ...clientes.clientes,
        const Cliente(id: 'c3', tallerId: 't1', nombreCompleto: 'Nuevo'),
      ];
      chat.conversaciones.add([_conv('x', 'c3')]);
      await _pausa();
      await _pausa();

      expect(clientes.llamadas, 2);
      expect(c.clienteDe(c.conversaciones.single)?.nombreCompleto, 'Nuevo');
      // Cualquier miembro del taller puede quitar un chat de su lista
      expect(c.puedeEliminar, isTrue);
    });

    test('un chat eliminado para el taller no se ve hasta que llega algo nuevo',
        () async {
      final chat = _ChatServiceFalso();
      final c = ChatListController(
        tallerId: 't1',
        rol: AppRole.tailor,
        chatService: chat,
        clienteService: _ClienteServiceFalso(),
      );
      await c.iniciar();
      Conversacion borrada({required int horasMensaje}) => Conversacion(
            id: 'a',
            tallerId: 't1',
            clienteId: 'c1',
            ultimoMensaje: 'hola',
            ultimoMensajeAt: _hoy.subtract(Duration(hours: horasMensaje)),
            noLeidosTaller: 4,
            createdAt: _hoy.subtract(const Duration(days: 3)),
            borradoTallerAt: _hoy.subtract(const Duration(hours: 2)),
          );

      // Último mensaje anterior a la eliminación: oculto y sin contar
      chat.conversaciones.add([borrada(horasMensaje: 3), _conv('b', 'c2')]);
      await _pausa();
      expect(c.visibles.map((v) => v.id), ['b']);
      expect(c.totalNoLeidos, 0);
      expect(c.hayChats, isTrue);

      // Llega un mensaje después de eliminarlo: reaparece
      chat.conversaciones.add([borrada(horasMensaje: 1)]);
      await _pausa();
      expect(c.visibles.single.id, 'a');
      expect(c.totalNoLeidos, 4);
    });

    test('eliminar quita el chat solo para el taller', () async {
      final chat = _ChatServiceFalso();
      final c = ChatListController(
        tallerId: 't1',
        rol: AppRole.tailor,
        chatService: chat,
        clienteService: _ClienteServiceFalso(),
      );
      await c.iniciar();
      chat.conversaciones.add([_conv('a', 'c1'), _conv('b', 'c2')]);
      await _pausa();

      expect(await c.eliminar(c.visibles.first), isNull);
      expect(chat.eliminadasParaMi, ['a']);
      expect(c.visibles.map((v) => v.id), ['b']);
    });

    test('abrir con cliente devuelve la conversación', () async {
      final c = ChatListController(
        tallerId: 't1',
        rol: AppRole.admin,
        chatService: _ChatServiceFalso(),
        clienteService: _ClienteServiceFalso(),
      );
      final r = await c.abrirConCliente('c1');
      expect(r.error, isNull);
      expect(r.conversacion?.clienteId, 'c1');
    });
  });

  group('ClientChatListController', () {
    Conversacion convCliente(String id, String registro, {int noLeidos = 0, int horas = 0}) =>
        Conversacion(
          id: id,
          tallerId: 'x',
          clienteId: registro,
          ultimoMensaje: 'hola',
          ultimoMensajeAt: _hoy.subtract(Duration(hours: horas)),
          noLeidosCliente: noLeidos,
          noLeidosTaller: 9,
          createdAt: _hoy,
        );

    test('escucha las conversaciones de sus registros y cuenta sus no leídos',
        () async {
      final chat = _ChatServiceFalso();
      final c = ClientChatListController(
        chatService: chat,
        clienteService: _ClienteServiceFalso(),
      );
      await c.iniciar();
      expect(chat.idsEscuchados, ['r1', 'r2']);

      chat.conversaciones.add([convCliente('a', 'r1', noLeidos: 2, horas: 1)]);
      await _pausa();

      // Cuenta los no leídos del cliente, no los del taller
      expect(c.totalNoLeidos, 2);
      expect(c.nombreTaller(c.visibles.single), 'Sastrería Elegance');
      // Solo queda por iniciar el chat con el otro taller
      expect(c.talleresSinChat.single.tallerNombre, 'Arreglos Diamante');

      c.buscar('diamante');
      expect(c.visibles, isEmpty);
    });

    test('un chat eliminado por el cliente se oculta y se puede volver a abrir',
        () async {
      final chat = _ChatServiceFalso();
      final c = ClientChatListController(
        chatService: chat,
        clienteService: _ClienteServiceFalso(),
      );
      await c.iniciar();
      final borrada = Conversacion(
        id: 'a',
        tallerId: 'tA',
        clienteId: 'r1',
        ultimoMensaje: 'hola',
        ultimoMensajeAt: _hoy.subtract(const Duration(hours: 3)),
        noLeidosCliente: 2,
        createdAt: _hoy.subtract(const Duration(days: 1)),
        borradoClienteAt: _hoy.subtract(const Duration(hours: 1)),
      );
      chat.conversaciones.add([borrada, convCliente('b', 'r2')]);
      await _pausa();

      expect(c.visibles.map((v) => v.id), ['b']);
      expect(c.totalNoLeidos, 0);
      // El taller del chat eliminado vuelve a estar disponible en Nuevo chat
      expect(c.talleresSinChat.single.tallerNombre, 'Sastrería Elegance');

      expect(await c.eliminar(c.visibles.single), isNull);
      expect(chat.eliminadasParaMi, ['b']);
      expect(c.hayChats, isFalse);
    });

    test('sin registros no hay nada que escuchar', () async {
      final clientes = _ClienteServiceFalso()..misRegistros = const [];
      final c = ClientChatListController(
        chatService: _ChatServiceFalso(),
        clienteService: clientes,
      );
      await c.iniciar();
      expect(c.registros, isEmpty);
      expect(c.talleresSinChat, isEmpty);
    });

    test('abrir con un taller usa su registro', () async {
      final c = ClientChatListController(
        chatService: _ChatServiceFalso(),
        clienteService: _ClienteServiceFalso(),
      );
      await c.iniciar();
      final r = await c.abrirConTaller(c.registros.first);
      expect(r.conversacion?.clienteId, 'r1');
    });
  });

  group('ChatController', () {
    test('desde el cliente: propios son los del cliente y marca leído al '
        'llegar uno del taller', () async {
      final chat = _ChatServiceFalso();
      final c = ChatController(
        conversacion: _conv('cv1', 'r1'),
        soyTaller: false,
        chatService: chat,
      )..iniciar();

      chat.mensajes.add([_msg('1', deTaller: false)]);
      await _pausa();
      expect(c.esPropio(c.mensajes.single), isTrue);
      expect(chat.marcadas, 0);

      chat.mensajes.add([_msg('1', deTaller: false), _msg('2', deTaller: true)]);
      await _pausa();
      expect(c.esPropio(c.mensajes.last), isFalse);
      expect(chat.marcadas, 1);
    });

    test('recibe mensajes y marca leído al llegar uno del cliente', () async {
      final chat = _ChatServiceFalso();
      final c = ChatController(conversacion: _conv('cv1', 'c1'), chatService: chat)
        ..iniciar();

      chat.mensajes.add([_msg('1', deTaller: true)]);
      await _pausa();
      expect(c.cargando, isFalse);
      expect(chat.marcadas, 0);

      chat.mensajes.add([_msg('1', deTaller: true), _msg('2', deTaller: false)]);
      await _pausa();
      expect(c.mensajes.length, 2);
      expect(chat.marcadas, 1);
    });

    test('envía texto limpio e ignora vacíos', () async {
      final chat = _ChatServiceFalso();
      final c = ChatController(conversacion: _conv('cv1', 'c1'), chatService: chat);

      expect(await c.enviar('   '), isNull);
      expect(chat.enviados, isEmpty);
      expect(await c.enviar('  Su traje está listo  '), isNull);
      expect(chat.enviados, ['Su traje está listo']);
      expect(c.enviando, isFalse);
    });

    test('devuelve el error si no se pudo enviar', () async {
      final chat = _ChatServiceFalso()
        ..errorEnvio = const PostgrestException(message: 'x', code: '42501');
      final c = ChatController(conversacion: _conv('cv1', 'c1'), chatService: chat);
      expect(await c.enviar('hola'), 'No tienes permiso para realizar esta acción.');
    });
  });

  test('fecha de chat relativa', () {
    expect(fechaChat(DateTime(2026, 10, 27, 9, 5), _hoy), '09:05');
    expect(fechaChat(DateTime(2026, 10, 26, 18), _hoy), 'Ayer');
    expect(fechaChat(DateTime(2026, 10, 23), _hoy), 'Viernes');
    expect(fechaChat(DateTime(2026, 10, 2), _hoy), '2 oct');
  });
}
