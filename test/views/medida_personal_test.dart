import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/controllers/medidas_controller.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/models/ficha_medidas.dart';
import 'package:modistapp/models/historial_medida.dart';
import 'package:modistapp/services/auth_service.dart';
import 'package:modistapp/services/medidas_service.dart';
import 'package:modistapp/views/medidas/ficha_medidas_form_view.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Sin renovación automática de sesión: no deja temporizadores pendientes
final _clienteFalso = SupabaseClient(
  'http://localhost',
  'test-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

class _Auth extends AuthService {
  _Auth() : super(client: _clienteFalso);

  @override
  User? get currentUser =>
      User(id: 'u-carla', appMetadata: const {}, userMetadata: const {}, aud: '', createdAt: '');
}

class _MedidasFalso extends MedidasService {
  _MedidasFalso() : super(client: _clienteFalso);

  Map<String, String>? guardadas;

  @override
  Future<List<FichaMedidas>> misFichas() async => [];

  @override
  Future<List<RegistroMedida>> historial(List<String> fichaIds) async => [];

  @override
  Future<FichaMedidas> crear({
    String? perfilId,
    String? clienteId,
    required String nombre,
    required String genero,
    required Map<String, String> datos,
    Map<String, SelloCamara> camara = const {},
    String? notas,
  }) async {
    guardadas = datos;
    return FichaMedidas(id: 'f1', nombre: nombre, genero: genero, datos: datos, updatedAt: DateTime(2026));
  }
}

void main() {
  test('el catálogo reconoce las medidas creadas por el cliente', () {
    final clave = MeasuresCatalog.clavePersonal('  Largo   de capa ');
    expect(clave, 'personal:Largo de capa');
    expect(MeasuresCatalog.esPersonal(clave), isTrue);
    expect(MeasuresCatalog.etiqueta(clave), 'Largo de capa');
    expect(MeasuresCatalog.unidad(clave), 'cm');

    final datos = {'cintura': '70', clave: '80'};
    expect(MeasuresCatalog.valores(datos), {'Cintura': '70 cm', 'Largo de capa': '80 cm'});
    final secciones = MeasuresCatalog.seccionesCon(MeasuresCatalog.dama, datos.keys);
    expect(secciones.last.titulo, MeasuresCatalog.tituloPersonales);
    expect(secciones.last.medidas.single.etiqueta, 'Largo de capa');

    final ficha = FichaMedidas(id: 'f', nombre: 'x', genero: MeasuresCatalog.dama, datos: datos, updatedAt: DateTime(2026));
    expect(ficha.registradas, 2);
  });

  testWidgets('el cliente crea una medida con su nombre y valor y se guarda', (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final servicio = _MedidasFalso();
    final controller = MedidasController.miCuenta(medidasService: servicio, authService: _Auth());
    await tester.pumpWidget(MaterialApp(home: FichaMedidasFormView(controller: controller)));
    await tester.pumpAndSettle();

    // Vista Lista: el botón de agregar queda al final de las secciones
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Agregar otra medida'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Agregar otra medida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear una medida nueva'));
    await tester.pumpAndSettle();

    // No deja repetir el nombre de una medida que ya existe
    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre de la medida'), 'cintura');
    await tester.enterText(find.widgetWithText(TextFormField, 'Medida'), '70');
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('Ya hay una medida con ese nombre'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre de la medida'), 'Largo de capa');
    await tester.enterText(find.widgetWithText(TextFormField, 'Medida'), '80');
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar'));
    await tester.pumpAndSettle();

    // Aparece en la sección "Mis medidas"
    expect(find.text(MeasuresCatalog.tituloPersonales), findsWidgets);
    expect(find.text('Largo de capa'), findsWidgets);

    await tester.scrollUntilVisible(find.textContaining('Guardar'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.textContaining('Guardar').last);
    await tester.pumpAndSettle();

    expect(servicio.guardadas, containsPair('personal:Largo de capa', '80'));

    // Deja terminar los avisos emergentes y desmonta la pantalla
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
