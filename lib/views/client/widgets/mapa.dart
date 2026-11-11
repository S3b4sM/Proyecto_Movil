import 'package:flutter/material.dart';

class BarradeBusqueda extends StatelessWidget {
  const new({
    super.key,
    required this.context,
    required this.primaryGreen,
    required this.textGrey,
    required this.textDark,
    this.onChanged,
    this.controller,
  });

  final BuildContext context;
  final Color primaryGreen;
  final Color textGrey;
  final Color textDark;

  /// Se llama con cada letra que se escribe en la búsqueda.
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.search, color: primaryGreen, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Buscar sastre o servicio...',
                hintStyle: TextStyle(
                  color: Color(0xFF9AA096),
                  fontSize: 14,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          Container(
            height: 24,
            width: 1,
            color: const Color(0xFFE2DED2),
            margin: const EdgeInsets.symmetric(horizontal: 8),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: Icon(Icons.tune_outlined, color: textDark, size: 20),
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}