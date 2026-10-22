import 'package:flutter/material.dart';

/// Vista de Mensajes / Chat del Cliente: Lista de conversaciones con talleres y sastrerías.
class ClientChatView extends StatelessWidget {
  const ClientChatView({super.key});

  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color borderColor = Color(0xFFE2E8F0);

  // Mock data: Conversaciones por taller (el título principal es el Taller/Sastrería)
  static const List<Map<String, dynamic>> _conversaciones = [
    {
      'taller': 'El Taller de Don Manuel',
      'ultimoMensaje': 'Tu traje ya está listo para la primera prueba de medidas.',
      'hora': '10:45 AM',
      'noLeidos': 2,
      'enLinea': true,
    },
    {
      'taller': 'Sastrería La Elegancia',
      'ultimoMensaje': 'Perfecto, hemos registrado los ajustes en el largo de la manga.',
      'hora': '09:15 AM',
      'noLeidos': 0,
      'enLinea': false,
    },
    {
      'taller': 'Sastrería & Modas Camila',
      'ultimoMensaje': 'Hola Camila, ¿recibieron la tela de satén para el vestido?',
      'hora': 'Ayer',
      'noLeidos': 0,
      'enLinea': true,
    },
    {
      'taller': 'Confecciones & Sastrería París',
      'ultimoMensaje': 'El abono del 50% quedó registrado en el sistema. ¡Gracias!',
      'hora': 'Lunes',
      'noLeidos': 0,
      'enLinea': false,
    },
    {
      'taller': 'Arreglos Rápidos El Diamante',
      'ultimoMensaje': 'Tus 2 pantalones ya están planchados y listos para entrega.',
      'hora': '18 Oct',
      'noLeidos': 0,
      'enLinea': false,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Mensajes',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.bold,
            color: textDark,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
        itemCount: _conversaciones.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          indent: 72,
          endIndent: 8,
          color: borderColor,
        ),
        itemBuilder: (context, index) {
          final chat = _conversaciones[index];
          final noLeidos = chat['noLeidos'] as int;
          final enLinea = chat['enLinea'] as bool;

          return Container(
            margin: const EdgeInsets.symmetric(vertical: 4.0),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14.0),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
              // Avatar con logo del taller e indicador de estado en línea
              leading: Stack(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: primaryGreen.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: primaryGreen.withValues(alpha: 0.15),
                        width: 1.5,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.storefront_outlined,
                        color: primaryGreen,
                        size: 26,
                      ),
                    ),
                  ),
                  if (enLinea)
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),

              // Nombre principal del Taller / Sastrería
              title: Text(
                chat['taller'] as String,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: noLeidos > 0 ? FontWeight.bold : FontWeight.w600,
                  color: textDark,
                ),
              ),

              // Último mensaje
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  chat['ultimoMensaje'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: noLeidos > 0 ? textDark : textGrey,
                    fontWeight: noLeidos > 0 ? FontWeight.w500 : FontWeight.normal,
                  ),
                ),
              ),

              // Hora y Badge de mensajes no leídos
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    chat['hora'] as String,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: noLeidos > 0 ? FontWeight.bold : FontWeight.normal,
                      color: noLeidos > 0 ? primaryGreen : textGrey,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (noLeidos > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: const BoxDecoration(
                        color: primaryGreen,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$noLeidos',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 16),
                ],
              ),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Abriendo chat con ${chat['taller']}'),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
