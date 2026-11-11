import 'package:flutter/material.dart';
import '../../../shared/widgets/marca.dart';

/// Logo de Modistapp (aguja, hilo y maniquí) con el nombre debajo, para
/// las pantallas de inicio de sesión y registro.
class AuthLogo extends StatelessWidget {
  final bool conNombre;

  const AuthLogo({super.key, this.conNombre = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(LogoModistapp.verde, height: 78, filterQuality: FilterQuality.high),
        if (conNombre) ...[
          const SizedBox(height: 14),
          const MarcaModistapp(tamano: 24),
        ],
      ],
    );
  }
}
