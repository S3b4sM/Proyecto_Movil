import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/models/cliente.dart';
import 'package:modistapp/models/conversacion.dart';
import 'package:modistapp/models/ficha_medidas.dart';
import 'package:modistapp/services/chat_service.dart';
import 'package:modistapp/services/cliente_service.dart';
import 'package:modistapp/views/medidas/compartir_ficha.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Sin renovación automática de sesión: no deja temporizadores pendientes
final _clienteFalso = SupabaseClient(
  'http://localhost',
  'test-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

class _Clientes extends ClienteService {
  _Clientes(this.registros) : super(client: _clienteFalso);
  final List<Cliente> registros;

  @override
  Future<List<Cliente>> obtenerMisRegistros() async => registros;
}

class _Chat extends ChatService {
  _Chat() : super(client: _clienteFalso);

  final enviadas = <(String conversacion, String taller, MedidasEnviadas medidas)>[];

  @override
  Future<Conversacion> obtenerOCrearConversacion({required String tallerId, required String clienteId}) async =>
      Conversacion(id: 'cv-$tallerId', tallerId: tallerId, clienteId: clienteId, createdAt: DateTime(2026));

  @override
  Future<void> enviarMedidas({
    required String conversacionId,
    required String tallerId,
    required MedidasEnviadas medidas,
    required String texto,
  }) async =>
      enviadas.add((conversacionId, tallerId, medidas));
}

final _ficha = FichaMedidas(
  id: 'f1',
  nombre: 'Medidas para blusa',
  genero: MeasuresCatalog.dama,
  datos: const {'busto': '92', 'personal:Largo de capa': '80'},
  updatedAt: DateTime(2026),
);

const _sara = Cliente(id: 'r1', tallerId: 't1', nombreCompleto: 'Laura', tallerNombre: 'Taller de Sara');
const _lucia = Cliente(id: 'r2', tallerId: 't2', nombreCompleto: 'Laura', tallerNombre: 'Modistería Lucía');

Future<void> _abrir(WidgetTester tester, List<Cliente> registros, _Chat chat) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => compartirFichaConTaller(
            context,
            _ficha,
            clienteService: _Clientes(registros),
            chatService: chat,
          ),
          child: const Text('compartir'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('compartir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin talleres avisa que primero debe escribirle a uno', (tester) async {
    final chat = _Chat();
    await _abrir(tester, const [], chat);
    expect(find.textContaining('Aún no estás en ningún taller'), findsOneWidget);
    expect(chat.enviadas, isEmpty);
  });

  testWidgets('con un taller confirma y le envía la ficha completa al chat', (tester) async {
    final chat = _Chat();
    await _abrir(tester, const [_sara], chat);

    expect(find.textContaining('Taller de Sara recibirá una copia'), findsOneWidget);
    await tester.tap(find.text('Compartir'));
    await tester.pumpAndSettle();

    final (conversacion, taller, medidas) = chat.enviadas.single;
    expect(conversacion, 'cv-t1');
    expect(taller, 't1');
    expect(medidas.fichaId, 'f1');
    // También las medidas que creó el cliente
    expect(medidas.datos, containsPair('personal:Largo de capa', '80'));
    expect(find.textContaining('Le compartiste "Medidas para blusa" a Taller de Sara'), findsOneWidget);
  });

  testWidgets('con varios talleres elige a cuál compartir', (tester) async {
    final chat = _Chat();
    await _abrir(tester, const [_sara, _lucia], chat);

    expect(find.text('Compartir con un taller'), findsOneWidget);
    await tester.tap(find.text('Modistería Lucía'));
    await tester.pumpAndSettle();

    expect(chat.enviadas.single.$2, 't2');
  });
}
