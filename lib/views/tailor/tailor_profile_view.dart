import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/tailor_profile_service.dart';

class TailorProfileView extends StatefulWidget {
  final String tallerId;

  const TailorProfileView({
    super.key,
    required this.tallerId,
  });

  @override
  State<TailorProfileView> createState() => _TailorProfileViewState();
}

class _TailorProfileViewState extends State<TailorProfileView> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TailorProfileService _profileService = TailorProfileService();

  bool _isLoading = true;
  bool _isUploadingPhoto = false;
  Map<String, dynamic>? _tallerData;
  List<String> _galeriaFotos = [];

  @override
  void initState() {
    super.initState();
    _fetchTallerData();
  }

  Future<void> _fetchTallerData() async {
    setState(() => _isLoading = true);
    try {
      final response = await _supabase
          .from('talleres')
          .select()
          .eq('id', widget.tallerId)
          .single();

      if (!mounted) return;
      setState(() {
        _tallerData = response;
        if (response['galeria'] != null) {
          _galeriaFotos = List<String>.from(response['galeria'] as List);
        }
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _subirFotoGaleria() async {
    setState(() => _isUploadingPhoto = true);
    try {
      final url = await _profileService.uploadTrabajoImage(widget.tallerId);
      if (url != null && mounted) {
        setState(() {
          _galeriaFotos.insert(0, url);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto agregada a la galería con éxito'),
            backgroundColor: Color(0xFF1A4331),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al subir imagen: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF1A4331)),
        ),
      );
    }

    final nombre = _tallerData?['name'] ?? _tallerData?['nombre'] ?? 'El Taller';
    final especialidad = _tallerData?['specialty'] ??
        _tallerData?['especialidad'] ??
        'Sastrería · Diseños a medida';
    final direccion = _tallerData?['address'] ??
        _tallerData?['direccion'] ??
        'Dirección no registrada';
    final bannerUrl = _tallerData?['banner_url'];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const BackButton(color: Colors.black87),
        title: const Text(
          'Mi Negocio',
          style: TextStyle(
            color: Color(0xFF1A4331),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.more_horiz, color: Colors.black87),
            onPressed: () {},
          )
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchTallerData,
        color: const Color(0xFF1A4331),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. HEADER: BANNER Y AVATAR SUPERPUESTO
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 180,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      image: bannerUrl != null
                          ? DecorationImage(
                              image: NetworkImage(bannerUrl),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: bannerUrl == null
                        ? const Icon(Icons.store, size: 60, color: Colors.white)
                        : null,
                  ),
                  Positioned(
                    left: 20,
                    bottom: -30,
                    child: Container(
                      width: 75,
                      height: 75,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A4331),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 8,
                          )
                        ],
                      ),
                      child: const Icon(
                        Icons.content_cut,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // 2. DETALLES DEL TALLER
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A4331),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      especialidad,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 18),
                        const SizedBox(width: 4),
                        const Text(
                          '4.8',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          ' (124 reseñas)',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            color: Colors.grey.shade500, size: 18),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            direccion,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // BOTÓN EDITAR PERFIL
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          // TODO: Navegar a vista de edición de taller
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF1A4331)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'Editar perfil',
                          style: TextStyle(
                            color: Color(0xFF1A4331),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 3. SECCIÓN SERVICIOS
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Servicios',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A4331),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {},
                      child: const Text(
                        'Ver todos',
                        style: TextStyle(
                          color: Color(0xFF2563EB),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // LISTA HORIZONTAL DE SERVICIOS
              SizedBox(
                height: 130,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _buildServiceItem('Trajes', 'https://picsum.photos/200?random=1'),
                    _buildServiceItem('Camisas', 'https://picsum.photos/200?random=2'),
                    _buildServiceItem('Pantalones', 'https://picsum.photos/200?random=3'),
                    _buildServiceItem('Uniformes', 'https://picsum.photos/200?random=4'),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 4. SECCIÓN FOTOS DEL NEGOCIO / TRABAJOS REALIZADOS
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Fotos del negocio',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A4331),
                      ),
                    ),
                    _isUploadingPhoto
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF1A4331),
                            ),
                          )
                        : IconButton(
                            icon: const Icon(Icons.add_a_photo,
                                color: Color(0xFF1A4331)),
                            onPressed: _subirFotoGaleria,
                          ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // GALERÍA HORIZONTAL DE FOTOS
              SizedBox(
                height: 120,
                child: _galeriaFotos.isEmpty
                    ? Center(
                        child: Text(
                          'No hay fotos cargadas aún',
                          style: TextStyle(color: Colors.grey.shade500),
                        ),
                      )
                    : ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _galeriaFotos.length,
                        itemBuilder: (context, index) {
                          return Container(
                            width: 120,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              image: DecorationImage(
                                image: NetworkImage(_galeriaFotos[index]),
                                fit: BoxFit.cover,
                              ),
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceItem(String nombre, String imgUrl) {
    return Container(
      margin: const EdgeInsets.only(right: 14),
      child: Column(
        children: [
          Container(
            width: 85,
            height: 90,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              image: DecorationImage(
                image: NetworkImage(imgUrl),
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            nombre,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
