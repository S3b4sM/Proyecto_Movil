import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:modistapp/services/taller_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'Guarda dirección y coordenadas en la misma actualización del taller',
    () async {
      var peticiones = 0;
      final cliente = SupabaseClient(
        'https://example.invalid',
        'test-key',
        httpClient: MockClient((request) async {
          peticiones++;
          expect(request.method, 'PATCH');
          expect(request.url.path, '/rest/v1/talleres');
          expect(request.url.queryParameters['id'], 'eq.t1');
          final datos = jsonDecode(request.body) as Map<String, dynamic>;
          expect(datos['address'], 'Dirección seleccionada');
          expect(datos['latitude'], 10.46);
          expect(datos['longitude'], -73.25);
          return http.Response(
            jsonEncode({
              ...datos,
              'id': 't1',
              'owner_id': 'u1',
              'created_at': '2026-11-09T00:00:00Z',
            }),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(cliente.dispose);
      final taller = await TallerService(client: cliente).actualizarDatos(
        't1',
        name: 'Taller',
        address: 'Dirección seleccionada',
        latitude: 10.46,
        longitude: -73.25,
      );
      expect(peticiones, 1);
      expect(taller.latitude, 10.46);
      expect(taller.longitude, -73.25);
    },
  );

  test(
    'Rechaza coordenadas incompletas o fuera de rango sin enviar datos',
    () async {
      final cliente = SupabaseClient(
        'https://example.invalid',
        'test-key',
        httpClient: MockClient(
          (_) async => throw StateError('No debe llamar a la red'),
        ),
      );
      addTearDown(cliente.dispose);
      final servicio = TallerService(client: cliente);
      for (final coordenadas in <(double?, double?)>[
        (10, null),
        (91, 10),
        (10, -181),
        (double.nan, 10),
      ]) {
        await expectLater(
          servicio.actualizarDatos(
            't1',
            name: 'Taller',
            latitude: coordenadas.$1,
            longitude: coordenadas.$2,
          ),
          throwsArgumentError,
        );
      }
    },
  );
}
