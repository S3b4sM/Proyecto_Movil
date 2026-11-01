/// Qué medir con la cámara y cómo.
class ConfigMedicion {
  final String genero;

  /// Medidas que se quieren (solo las que salen con la cámara).
  final List<String> claves;
  final double estaturaCm;

  /// Otra persona sostiene el celular (cámara trasera). Si no, la persona
  /// se mide sola con la cámara frontal y el celular apoyado.
  final bool asistido;

  /// Guía por voz.
  final bool voz;

  /// Además de la foto de frente, hace falta la de lado (contornos).
  final bool conLado;

  const ConfigMedicion({
    required this.genero,
    required this.claves,
    required this.estaturaCm,
    required this.asistido,
    required this.voz,
    required this.conLado,
  });
}
