import 'package:flutter/material.dart';

/// Abre las fotos a pantalla completa empezando por [inicial]. Se pasa
/// de una a otra deslizando y se puede hacer zoom con dos dedos. Si se
/// pasa [onDescargar], la barra muestra un botón para descargar la foto.
void abrirVisorFotos(
  BuildContext context,
  List<String> urls,
  int inicial, {
  Future<void> Function(String url)? onDescargar,
}) {
  Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) =>
          _VisorFotos(urls: urls, inicial: inicial, onDescargar: onDescargar),
      transitionsBuilder: (_, animacion, _, child) =>
          FadeTransition(opacity: animacion, child: child),
    ),
  );
}

class _VisorFotos extends StatefulWidget {
  final List<String> urls;
  final int inicial;
  final Future<void> Function(String url)? onDescargar;

  const _VisorFotos({
    required this.urls,
    required this.inicial,
    this.onDescargar,
  });

  @override
  State<_VisorFotos> createState() => _VisorFotosState();
}

class _VisorFotosState extends State<_VisorFotos> {
  late final PageController _paginas =
      PageController(initialPage: widget.inicial);
  late int _actual = widget.inicial;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${_actual + 1} de ${widget.urls.length}',
          style: const TextStyle(fontSize: 16),
        ),
        centerTitle: true,
        actions: [
          if (widget.onDescargar != null)
            IconButton(
              tooltip: 'Descargar imagen',
              icon: const Icon(Icons.download_rounded),
              onPressed: () => widget.onDescargar!(widget.urls[_actual]),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _paginas,
        itemCount: widget.urls.length,
        onPageChanged: (i) => setState(() => _actual = i),
        itemBuilder: (context, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: Image.network(
              widget.urls[i],
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progreso) => progreso == null
                  ? child
                  : const CircularProgressIndicator(color: Colors.white),
              errorBuilder: (_, _, _) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 64,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
