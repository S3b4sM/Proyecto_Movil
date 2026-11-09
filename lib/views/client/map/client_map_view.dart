import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_error.dart';
import '../widgets/mapa.dart';
import '../orders/solicitar_pedido_view.dart';

class ClientMapView extends StatefulWidget {
  const ClientMapView({super.key});

  @override
  State<ClientMapView> createState() => _ClientMapViewState();
}

class _ClientMapViewState extends State<ClientMapView> {
  final _supabase = Supabase.instance.client;
  final Color primaryGreen = const Color(0xFF1A4331);
  GoogleMapController? _mapController;

  // Posición inicial por defecto (ej: Valledupar)
  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(10.46314, -73.25322),
    zoom: 14.0,
  );

  List<Map<String, dynamic>> _sastres = [];
  Set<Marker> _markers = {};
  bool _isLoading = true;
  String? _error;
  RealtimeChannel? _canal;

  @override
  void initState() {
    super.initState();
    _cargarTalleresDesdeSupabase();
    _canal = _supabase
        .channel('mapa-talleres')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'talleres',
          callback: (_) => _cargarTalleresDesdeSupabase(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_canal != null) unawaited(_supabase.removeChannel(_canal!));
    _mapController?.dispose();
    super.dispose();
  }

  bool _ubicacionValida(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;

  Future<void> _centrarTalleres() async {
    final mapa = _mapController;
    if (mapa == null || _markers.isEmpty) return;
    final puntos = _markers.map((m) => m.position).toList();
    if (puntos.length == 1) {
      await mapa.animateCamera(CameraUpdate.newLatLngZoom(puntos.first, 15));
      return;
    }
    var sur = puntos.first.latitude, norte = sur;
    var oeste = puntos.first.longitude, este = oeste;
    for (final punto in puntos.skip(1)) {
      if (punto.latitude < sur) sur = punto.latitude;
      if (punto.latitude > norte) norte = punto.latitude;
      if (punto.longitude < oeste) oeste = punto.longitude;
      if (punto.longitude > este) este = punto.longitude;
    }
    if (sur == norte && oeste == este) {
      await mapa.animateCamera(CameraUpdate.newLatLngZoom(puntos.first, 15));
    } else {
      await mapa.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(sur, oeste),
            northeast: LatLng(norte, este),
          ),
          60,
        ),
      );
    }
  }

  Future<void> _cargarTalleresDesdeSupabase() async {
    if (!mounted) return;
    try {
      // El directorio usa las coordenadas guardadas al registrar el taller.
      final response = await _supabase
          .from('talleres')
          .select(
            'id, name, specialty, description, address, latitude, longitude',
          );

      final List<Map<String, dynamic>> listaTalleres =
          List<Map<String, dynamic>>.from(response);
      final Set<Marker> nuevosMarcadores = {};

      for (var sastre in listaTalleres) {
        final double? lat = sastre['latitude']?.toDouble();
        final double? lng = sastre['longitude']?.toDouble();

        // Solo agregamos marcador si tiene coordenadas válidas registradas
        if (_ubicacionValida(lat, lng)) {
          nuevosMarcadores.add(
            Marker(
              markerId: MarkerId(sastre['id'].toString()),
              position: LatLng(lat!, lng!),
              infoWindow: InfoWindow(
                title: sastre['name'] ?? 'Taller',
                snippet: sastre['specialty'] ?? sastre['description'] ?? '',
                onTap: () => _abrirSastreria(sastre),
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueGreen,
              ),
            ),
          );
        }
      }

      if (mounted) {
        setState(() {
          _sastres = listaTalleres;
          _markers = nuevosMarcadores;
          _error = null;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = mensajeDeError(e);
        });
      }
    }
  }

  void _abrirSastreria(Map<String, dynamic> sastre) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SolicitarPedidoView(
          tallerId: sastre['id'].toString(),
          tallerNombre: sastre['name'] ?? 'Taller',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // MAPA DE GOOGLE
          _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF1A4331)),
                )
              : GoogleMap(
                  initialCameraPosition: _initialPosition,
                  markers: _markers,
                  onMapCreated: (GoogleMapController controller) {
                    _mapController = controller;
                    _centrarTalleres();
                  },
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.sizeOf(context).height * 0.4,
                  ),
                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: BarradeBusqueda(
                context: context,
                primaryGreen: primaryGreen,
                textGrey: const Color(0xFF64748B),
                textDark: const Color(0xFF0F172A),
              ),
            ),
          ),

          DraggableScrollableSheet(
            initialChildSize: 0.4,
            minChildSize: 0.15,
            maxChildSize: 0.8,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(20),
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Talleres disponibles',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${_sastres.length} disponibles',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF475569),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          if (_error != null) ...[
                            Text(
                              _error!,
                              style: const TextStyle(color: Colors.red),
                            ),
                            TextButton(
                              onPressed: _cargarTalleresDesdeSupabase,
                              child: const Text('Reintentar'),
                            ),
                          ],
                          if (_sastres.isEmpty && _error == null)
                            const Padding(
                              padding: EdgeInsets.only(top: 40),
                              child: Center(
                                child: Text(
                                  'No hay talleres disponibles.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          else
                            ..._sastres.map(
                              (sastre) => _buildSastreCard(sastre),
                            ),
                        ],
                      ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSastreCard(Map<String, dynamic> sastre) {
    final double? lat = sastre['latitude']?.toDouble();
    final double? lng = sastre['longitude']?.toDouble();

    return GestureDetector(
      onTap: () {
        if (_ubicacionValida(lat, lng) && _mapController != null) {
          _mapController!.animateCamera(
            CameraUpdate.newLatLngZoom(LatLng(lat!, lng!), 16.0),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.storefront_outlined,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sastre['name'] ?? 'Taller',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sastre['specialty'] ??
                        sastre['description'] ??
                        'Servicios de sastrería',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (!_ubicacionValida(lat, lng))
                    const Text(
                      'Ubicación pendiente',
                      style: TextStyle(fontSize: 11, color: Colors.orange),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 12,
                        color: Color(0xFF64748B),
                      ),
                      Expanded(
                        child: Text(
                          ' ${sastre['address'] ?? 'Sin dirección'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            GestureDetector(
              onTap: () => _abrirSastreria(sastre),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF22C55E),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Ver',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF166534),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
