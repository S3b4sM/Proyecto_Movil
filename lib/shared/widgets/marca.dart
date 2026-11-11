import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_tema.dart';

/// Rutas del logo (aguja, hilo y maniquí formando una M).
class LogoModistapp {
  LogoModistapp._();

  /// Verde musgo, para fondos claros.
  static const verde = 'lib/assets/images/logo_marca.png';

  /// Marfil, para fondos verdes.
  static const crema = 'lib/assets/images/logo_marca_crema.png';
}

/// "MODISTAPP" con su subtítulo, centrado en la parte de arriba de las
/// pantallas de inicio (como el nombre de una marca en una revista).
class MarcaModistapp extends StatelessWidget {
  /// Sobre fondo verde se pinta en marfil.
  final bool sobreOscuro;
  final double tamano;
  final String subtitulo;

  const MarcaModistapp({
    super.key,
    this.sobreOscuro = false,
    this.tamano = 22,
    this.subtitulo = 'SASTRERÍA A TU MEDIDA',
  });

  @override
  Widget build(BuildContext context) {
    final color = sobreOscuro ? AppColors.marfil : AppColors.musgo;
    return Semantics(
      label: 'Modistapp',
      header: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'MODISTAPP',
            style: TextStyle(
              fontFamily: AppFuentes.marca,
              fontSize: tamano,
              fontWeight: FontWeight.w600,
              letterSpacing: tamano * 0.22,
              height: 1.05,
              color: color,
            ),
          ),
          if (subtitulo.isNotEmpty) ...[
            SizedBox(height: tamano * 0.12),
            Text(
              subtitulo,
              style: TextStyle(
                fontFamily: AppFuentes.texto,
                fontSize: (tamano * 0.36).clamp(7.5, 14).toDouble(),
                fontWeight: FontWeight.w400,
                letterSpacing: tamano * 0.13,
                color: sobreOscuro ? AppColors.eucalipto : AppColors.salvia,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// AppBar de las pantallas principales: la marca centrada, como en las
/// tiendas de lujo, y las acciones de cada pantalla a los lados.
class BarraMarca extends StatelessWidget implements PreferredSizeWidget {
  final Widget? izquierda;
  final List<Widget> acciones;

  const BarraMarca({super.key, this.izquierda, this.acciones = const []});

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 64,
      backgroundColor: AppColors.marfil,
      automaticallyImplyLeading: false,
      leading: izquierda,
      centerTitle: true,
      title: const MarcaModistapp(),
      actions: [...acciones, const SizedBox(width: 6)],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: AppColors.lino),
      ),
    );
  }
}

/// Una pestaña de la barra inferior.
class ItemBarra {
  final IconData icono;
  final IconData iconoActivo;
  final String etiqueta;

  /// Número en el globito (mensajes sin leer); 0 lo oculta.
  final int insignia;

  const ItemBarra(this.icono, this.iconoActivo, this.etiqueta, {this.insignia = 0});
}

/// Barra inferior verde musgo con íconos marfil y etiquetas en mayúsculas
/// espaciadas. La pestaña activa lleva una línea fina encima.
class BarraInferiorMarca extends StatelessWidget {
  final int indice;
  final ValueChanged<int> onTap;
  final List<ItemBarra> items;

  const BarraInferiorMarca({super.key, required this.indice, required this.onTap, required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.musgo,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(child: _Pestana(item: items[i], activa: i == indice, onTap: () => onTap(i))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pestana extends StatelessWidget {
  final ItemBarra item;
  final bool activa;
  final VoidCallback onTap;

  const _Pestana({required this.item, required this.activa, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = activa ? AppColors.marfil : AppColors.eucalipto;
    return Semantics(
      button: true,
      selected: activa,
      label: item.etiqueta,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        highlightColor: Colors.transparent,
        splashColor: AppColors.marfil.withValues(alpha: 0.12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: activa ? 22 : 0,
              height: 2,
              margin: const EdgeInsets.only(bottom: 8),
              color: AppColors.marfil,
            ),
            Badge(
              isLabelVisible: item.insignia > 0,
              backgroundColor: AppColors.marfil,
              textColor: AppColors.musgo,
              label: Text(item.insignia > 99 ? '99+' : '${item.insignia}'),
              child: Icon(activa ? item.iconoActivo : item.icono, color: color, size: 22),
            ),
            const SizedBox(height: 5),
            Text(
              item.etiqueta.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                fontFamily: AppFuentes.texto,
                fontSize: 9.5,
                letterSpacing: 1.3,
                fontWeight: activa ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Título de sección al estilo editorial: etiqueta en mayúsculas a la
/// izquierda y, opcional, "VER TODO" a la derecha.
class TituloSeccion extends StatelessWidget {
  final String texto;
  final String? accion;
  final VoidCallback? onAccion;

  const TituloSeccion(this.texto, {super.key, this.accion, this.onAccion});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(texto.toUpperCase(), style: AppTextos.etiqueta)),
        if (accion != null)
          InkWell(
            onTap: onAccion,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Text(
                accion!.toUpperCase(),
                style: AppTextos.etiquetaSuave.copyWith(
                  color: AppColors.bosque,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.niebla,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
