import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/app_tema.dart';
import '../../core/formatos.dart';
import '../../models/notificacion.dart';
import '../../services/notificaciones_service.dart';

/// Campana de la barra de arriba con el número de notificaciones sin leer.
/// Escucha en tiempo real: cuando llega una nueva con la app abierta
/// avisa abajo; al tocarla se abre la lista y [onAbrir] lleva a lo que
/// corresponde (pedido, chat, cita...).
class CampanaNotificaciones extends StatefulWidget {
  final ValueChanged<Notificacion> onAbrir;

  /// Solo para pruebas.
  final NotificacionesService? servicio;

  const CampanaNotificaciones({super.key, required this.onAbrir, this.servicio});

  @override
  State<CampanaNotificaciones> createState() => _CampanaNotificacionesState();
}

class _CampanaNotificacionesState extends State<CampanaNotificaciones> {
  late final NotificacionesService _servicio = widget.servicio ?? NotificacionesService();
  final ValueNotifier<List<Notificacion>> _lista = ValueNotifier(const []);
  StreamSubscription<List<Notificacion>>? _suscripcion;
  String? _error;

  /// Las que ya estaban al abrir la app no se anuncian.
  Set<String>? _vistas;

  @override
  void initState() {
    super.initState();
    _suscripcion = _servicio.escuchar().listen(_recibir, onError: (Object e) {
      if (mounted) setState(() => _error = mensajeDeError(e));
    });
  }

  @override
  void dispose() {
    _suscripcion?.cancel();
    _lista.dispose();
    super.dispose();
  }

  void _recibir(List<Notificacion> lista) {
    final primeraVez = _vistas == null;
    final nuevas = primeraVez
        ? const <Notificacion>[]
        : [for (final n in lista) if (!n.leida && !_vistas!.contains(n.id)) n];
    _vistas = {...?_vistas, for (final n in lista) n.id};
    _lista.value = lista;
    if (mounted) setState(() => _error = null);
    if (nuevas.isNotEmpty && mounted) _anunciar(nuevas.first);
  }

  /// Aviso flotante de la notificación que acaba de llegar.
  void _anunciar(Notificacion n) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 5),
        content: Row(
          children: [
            Icon(n.icono, color: AppColors.marfil, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (n.cuerpo.isNotEmpty)
                    Text(n.cuerpo, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.niebla)),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(label: 'VER', textColor: AppColors.marfil, onPressed: () => _abrir(n)),
      ));
  }

  Future<void> _abrir(Notificacion n) async {
    if (!n.leida) {
      try {
        await _servicio.marcarLeida(n.id);
      } catch (_) {
        // Si falla, la notificación sigue sin leer; no bloquea abrirla
      }
    }
    widget.onAbrir(n);
  }

  void _mostrarLista() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.94,
        builder: (ctx, scroll) => ValueListenableBuilder<List<Notificacion>>(
          valueListenable: _lista,
          builder: (ctx, lista, _) => _ListaNotificaciones(
            lista: lista,
            error: _error,
            scroll: scroll,
            onTocar: (n) {
              Navigator.pop(ctx);
              _abrir(n);
            },
            onLeerTodas: () async {
              try {
                await _servicio.marcarTodasLeidas();
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
                }
              }
            },
            onBorrarLeidas: () => _servicio.borrarLeidas().catchError((_) {}),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Notificacion>>(
      valueListenable: _lista,
      builder: (context, lista, _) {
        final sinLeer = lista.where((n) => !n.leida).length;
        return IconButton(
          tooltip: sinLeer == 0 ? 'Notificaciones' : '$sinLeer notificaciones sin leer',
          onPressed: _mostrarLista,
          icon: Badge(
            isLabelVisible: sinLeer > 0,
            backgroundColor: AppColors.musgo,
            textColor: AppColors.marfil,
            label: Text(sinLeer > 99 ? '99+' : '$sinLeer'),
            child: Icon(
              sinLeer > 0 ? Icons.notifications_rounded : Icons.notifications_none_rounded,
              color: AppColors.musgo,
            ),
          ),
        );
      },
    );
  }
}

class _ListaNotificaciones extends StatelessWidget {
  final List<Notificacion> lista;
  final String? error;
  final ScrollController scroll;
  final ValueChanged<Notificacion> onTocar;
  final VoidCallback onLeerTodas;
  final VoidCallback onBorrarLeidas;

  const _ListaNotificaciones({
    required this.lista,
    required this.error,
    required this.scroll,
    required this.onTocar,
    required this.onLeerTodas,
    required this.onBorrarLeidas,
  });

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    bool esHoy(DateTime d) => d.year == hoy.year && d.month == hoy.month && d.day == hoy.day;
    final deHoy = lista.where((n) => esHoy(n.fecha)).toList();
    final antes = lista.where((n) => !esHoy(n.fecha)).toList();
    final sinLeer = lista.any((n) => !n.leida);

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: AppColors.niebla, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Text('Notificaciones', style: AppTextos.titulo)),
            if (sinLeer)
              TextButton(onPressed: onLeerTodas, child: const Text('MARCAR LEÍDAS', style: TextStyle(fontSize: 11.5, letterSpacing: 1))),
          ],
        ),
        const SizedBox(height: 4),
        const Text('Solicitudes, pedidos, citas y mensajes al instante.',
            style: TextStyle(color: AppColors.textGrey, fontSize: 13)),
        const SizedBox(height: 16),
        if (error != null)
          Text(error!, style: const TextStyle(color: AppColors.textGrey))
        else if (lista.isEmpty)
          const _Vacio()
        else ...[
          if (deHoy.isNotEmpty) ...[
            const Text('HOY', style: AppTextos.etiquetaSuave),
            const SizedBox(height: 8),
            for (final n in deHoy) _Fila(n: n, onTap: () => onTocar(n)),
            const SizedBox(height: 14),
          ],
          if (antes.isNotEmpty) ...[
            const Text('ANTES', style: AppTextos.etiquetaSuave),
            const SizedBox(height: 8),
            for (final n in antes) _Fila(n: n, onTap: () => onTocar(n)),
          ],
          if (lista.any((n) => n.leida))
            Center(
              child: TextButton.icon(
                onPressed: onBorrarLeidas,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Borrar las leídas'),
                style: TextButton.styleFrom(foregroundColor: AppColors.textGrey),
              ),
            ),
        ],
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  final Notificacion n;
  final VoidCallback onTap;

  const _Fila({required this.n, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final minutos = ahora.difference(n.fecha).inMinutes;
    final cuando = minutos < 1
        ? 'Ahora'
        : minutos < 60
            ? 'Hace $minutos min'
            : minutos < 60 * 24
                ? 'Hace ${minutos ~/ 60} h'
                : fechaCorta(n.fecha);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: n.leida ? Colors.transparent : AppColors.lino.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lino),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: n.leida ? AppColors.lino : AppColors.musgo,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(n.icono, size: 19, color: n.leida ? AppColors.bosque : AppColors.marfil),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.titulo,
                        style: TextStyle(
                          fontWeight: n.leida ? FontWeight.w500 : FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      if (n.cuerpo.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(n.cuerpo,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: AppColors.textGrey, height: 1.35)),
                      ],
                      const SizedBox(height: 4),
                      Text(cuando.toUpperCase(), style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5)),
                    ],
                  ),
                ),
                if (!n.leida)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 6, left: 6),
                    decoration: const BoxDecoration(color: AppColors.salvia, shape: BoxShape.circle),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.notifications_none_rounded, size: 44, color: AppColors.niebla),
          SizedBox(height: 10),
          Text('Todo al día', style: AppTextos.subtitulo),
          SizedBox(height: 4),
          Text('Aquí verás las solicitudes, pedidos, citas y mensajes nuevos.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textGrey)),
        ],
      ),
    );
  }
}
