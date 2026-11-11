import 'package:flutter/material.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_error.dart';
import '../../../services/chat_service.dart';
import '../../../services/taller_service.dart';
import '../../chat/chat_view.dart';
import '../../tailor/agenda/cita_sheets.dart';
import '../../tailor/tailor_profile_view.dart';
import '../orders/solicitar_pedido_view.dart';

/// Abre el perfil del negocio de un taller tal como lo ve un cliente.
Future<void> abrirPerfilTaller(BuildContext context, {required String tallerId, required String nombre}) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => PerfilTallerView(tallerId: tallerId, nombre: nombre)),
  );
}

/// Perfil del negocio para el cliente (desde el mapa): lo mismo que el
/// taller publica en "Mi Negocio", solo lectura, y al final los botones
/// para solicitar un pedido o escribirle por el chat.
class PerfilTallerView extends StatelessWidget {
  final String tallerId;
  final String nombre;

  const PerfilTallerView({super.key, required this.tallerId, required this.nombre});

  @override
  Widget build(BuildContext context) {
    return TailorProfileView(
      tallerId: tallerId,
      vistaCliente: true,
      pie: AccionesTaller(tallerId: tallerId, nombre: nombre),
    );
  }
}

/// "Solicitar pedido" y "Escribir al taller".
class AccionesTaller extends StatefulWidget {
  final String tallerId;
  final String nombre;

  const AccionesTaller({super.key, required this.tallerId, required this.nombre});

  @override
  State<AccionesTaller> createState() => _AccionesTallerState();
}

class _AccionesTallerState extends State<AccionesTaller> {
  bool _abriendoChat = false;
  bool _pidiendoCita = false;

  /// Cita para medidas o prueba en un día y hora en que el taller abre.
  Future<void> _pedirCita() async {
    setState(() => _pidiendoCita = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final taller = await TallerService().obtenerTaller(widget.tallerId);
      if (!mounted) return;
      setState(() => _pidiendoCita = false);
      await mostrarSolicitarCita(context, taller: taller);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
      if (mounted) setState(() => _pidiendoCita = false);
    }
  }

  void _solicitar() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SolicitarPedidoView(tallerId: widget.tallerId, tallerNombre: widget.nombre),
      ),
    );
  }

  /// Abre (o crea) la conversación con el taller; si es la primera vez,
  /// el cliente queda registrado en ese taller.
  Future<void> _escribir() async {
    if (_abriendoChat) return;
    setState(() => _abriendoChat = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final conversacion = await ChatService().conversacionConTaller(widget.tallerId);
      if (!mounted) return;
      final nombre = widget.nombre.trim();
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatView(
            conversacion: conversacion,
            soyTaller: false,
            titulo: nombre.isEmpty ? 'Taller' : nombre,
            subtitulo: 'Taller',
            iniciales: nombre.isEmpty ? 'T' : nombre[0].toUpperCase(),
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('No se pudo abrir el chat: ${mensajeDeError(e)}'),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _abriendoChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryGreen, AppColors.accentGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.content_cut, color: AppColors.gold, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '¿Listo para tu prenda?',
                  style: TextStyle(
                    fontFamily: 'Cormorant',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cuéntale a ${widget.nombre} qué necesitas o escríbele para resolver tus dudas antes de pedir.',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _solicitar,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryGreen,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: const Text('Solicitar pedido', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _abriendoChat ? null : _escribir,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white70),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _abriendoChat
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.chat_bubble_outline_rounded),
            label: const Text('Escribir al taller', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: _pidiendoCita ? null : _pedirCita,
            style: TextButton.styleFrom(foregroundColor: AppColors.marfil, minimumSize: const Size.fromHeight(46)),
            icon: _pidiendoCita
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(color: AppColors.marfil, strokeWidth: 2))
                : const Icon(Icons.calendar_month_outlined),
            label: const Text('Pedir una cita (medidas o prueba)',
                style: TextStyle(fontWeight: FontWeight.w600, decoration: TextDecoration.underline,
                    decorationColor: AppColors.eucalipto)),
          ),
        ],
      ),
    );
  }
}
