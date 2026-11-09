import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AddressService {
  static Future<List<Map<String, dynamic>>> buscarDireccionesOSM(String query) async {
    if (query.trim().length < 2) return [];

    // Añadimos Valledupar explícitamente y delimitamos las coordenadas de la ciudad (viewbox)
    final searchQuery = '$query, Valledupar, Cesar, Colombia';
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(searchQuery)}&format=json&addressdetails=1&limit=8&viewbox=-73.28,10.49,-73.22,10.43',
    );

    try {
      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'Modistapp-Valledupar-Dev/1.0 (soporte@modistapp.com)',
          'Accept-Language': 'es',
        },
      );

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);
        return data.map((item) {
          return {
            'direccion': item['display_name'] as String,
            'lat': double.parse(item['lat']),
            'lng': double.parse(item['lon']),
          };
        }).toList();
      }
    } catch (e) {
      debugPrint('Error buscando dirección en OSM: $e');
    }
    return [];
  }
}