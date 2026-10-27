import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/supabase_config.dart';
import 'views/auth/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  runApp(const MyApp());
}

final supabase = Supabase.instance.client;

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Modistapp',
      debugShowCheckedModeBanner: false,
      // Restaura la sesión guardada; si no hay, muestra el login
      home: const AuthGate(),
      routes: {
        // Tras cerrar sesión: vuelve a AuthGate, que muestra el login y
        // reacciona al iniciar sesión (LoginView solo ya no navega)
        '/login': (context) => const AuthGate(),
      },
    );
  }
}
