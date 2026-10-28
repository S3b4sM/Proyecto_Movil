import 'package:flutter/material.dart';
import '../../../controllers/medidas_controller.dart';
import '../../../controllers/tailor_clientes_controller.dart';
import '../../../core/app_colors.dart';
import '../../../models/cliente.dart';
import '../../medidas/fichas_medidas_view.dart';
import 'cliente_form_sheet.dart';

/// Ficha de un cliente del taller: datos de contacto, sus medidas (las que
/// registró él y las del taller) y acciones.
class ClienteDetalleView extends StatefulWidget {
  final Cliente cliente;
  final TailorClientesController clientesController;
  final void Function(String clienteId)? onEscribirCliente;

  /// Solo para pruebas y vistas previas.
  final MedidasController? medidasController;

  const ClienteDetalleView({
    super.key,
    required this.cliente,
    required this.clientesController,
    this.onEscribirCliente,
    this.medidasController,
  });

  @override
  State<ClienteDetalleView> createState() => _ClienteDetalleViewState();
}

class _ClienteDetalleViewState extends State<ClienteDetalleView> {
  late Cliente _cliente = widget.cliente;
  late MedidasController _medidas;

  @override
  void initState() {
    super.initState();
    _medidas = widget.medidasController ?? MedidasController.deCliente(_cliente);
    _medidas.addListener(_alCambiarMedidas);
    _medidas.cargar();
  }

  @override
  void dispose() {
    _medidas.removeListener(_alCambiarMedidas);
    if (widget.medidasController == null) _medidas.dispose();
    super.dispose();
  }

  int _fichasAntes = -1;

  // Mantiene al día el conteo de la lista de clientes
  void _alCambiarMedidas() {
    if (_medidas.cargando || _medidas.fichas.length == _fichasAntes) return;
    _fichasAntes = _medidas.fichas.length;
    widget.clientesController.recontarFichas();
  }

  Future<void> _editar() async {
    final editado = await mostrarClienteForm(
      context,
      widget.clientesController,
      existente: _cliente,
    );
    if (editado == null || !mounted) return;
    final enlazoCuenta = editado.perfilId != _cliente.perfilId;
    setState(() => _cliente = editado);
    if (enlazoCuenta) {
      // Ahora puede tener fichas en su cuenta: recargar con el nuevo enlace
      _medidas.removeListener(_alCambiarMedidas);
      if (widget.medidasController == null) _medidas.dispose();
      _medidas = MedidasController.deCliente(editado)
        ..addListener(_alCambiarMedidas)
        ..cargar();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Cliente actualizado'),
      backgroundColor: AppColors.verde,
    ));
  }

  Future<void> _eliminar() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text(
          '¿Eliminar a ${_cliente.nombreCompleto} del taller? '
          'Las medidas que registró el taller también se borrarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    final error = await widget.clientesController.eliminar(_cliente);
    if (error == null) navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(error ?? 'Cliente eliminado'),
      backgroundColor: error == null ? AppColors.verde : AppColors.error,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final escribir = widget.onEscribirCliente;

    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textoOscuro,
        title: const Text(
          'Cliente',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == 'editar' ? _editar() : _eliminar(),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'editar', child: Text('Editar datos')),
              if (widget.clientesController.puedeEliminar)
                const PopupMenuItem(
                  value: 'eliminar',
                  child: Text('Eliminar cliente',
                      style: TextStyle(color: AppColors.error)),
                ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => agregarFicha(context, _medidas),
        backgroundColor: AppColors.verde,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.straighten),
        label: const Text('Nueva ficha',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: _medidas.cargar,
        color: AppColors.verde,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Cabecera(
                      cliente: _cliente,
                      onEditar: _editar,
                      onEscribir: escribir == null
                          ? null
                          : () => escribir(_cliente.id),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Medidas',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textoOscuro,
                            ),
                          ),
                        ),
                        if (_cliente.tieneCuenta)
                          const Text(
                            'Compartidas con el cliente',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textoGris,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FichasMedidasLista(controller: _medidas),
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

class _Cabecera extends StatelessWidget {
  final Cliente cliente;
  final VoidCallback onEditar;
  final VoidCallback? onEscribir;

  const _Cabecera({
    required this.cliente,
    required this.onEditar,
    this.onEscribir,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.verdeSuave,
                child: Text(
                  cliente.iniciales,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.verde,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cliente.nombreCompleto,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _EtiquetaApp(tieneCuenta: cliente.tieneCuenta),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Contacto(
            icono: Icons.phone_outlined,
            texto: cliente.telefono,
            vacio: 'Sin teléfono',
          ),
          _Contacto(
            icono: Icons.mail_outline,
            texto: cliente.email,
            vacio: 'Sin correo',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEditar,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.verde,
                    side: const BorderSide(color: AppColors.verde),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar'),
                ),
              ),
              if (onEscribir != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onEscribir,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.verde,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Escribir'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _EtiquetaApp extends StatelessWidget {
  final bool tieneCuenta;

  const _EtiquetaApp({required this.tieneCuenta});

  @override
  Widget build(BuildContext context) {
    final color = tieneCuenta ? AppColors.verde : AppColors.textoGris;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: tieneCuenta ? AppColors.verdeSuave : AppColors.fondo,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            tieneCuenta ? Icons.phone_iphone : Icons.person_outline,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            tieneCuenta ? 'Usa Modistapp' : 'Sin cuenta en la app',
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _Contacto extends StatelessWidget {
  final IconData icono;
  final String? texto;
  final String vacio;

  const _Contacto({required this.icono, required this.texto, required this.vacio});

  @override
  Widget build(BuildContext context) {
    final valor = texto?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icono, size: 18, color: AppColors.textoGris),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              valor.isEmpty ? vacio : valor,
              style: TextStyle(
                fontSize: 14,
                color: valor.isEmpty ? AppColors.textoGris : AppColors.textoOscuro,
                fontStyle: valor.isEmpty ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
