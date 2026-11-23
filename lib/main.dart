import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/app_tema.dart';
import 'core/sesion.dart';
import 'core/supabase_config.dart';
import 'views/auth/auth_gate.dart';
import 'views/auth/splash_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
    // La sesión solo vive en memoria: al cerrar la app hay que volver a
    // iniciar sesión (ver core/sesion.dart)
    authOptions: FlutterAuthClientOptions(
      localStorage: SesionEnMemoria(claveSesion: claveSesionPara(SupabaseConfig.url)),
    ),
  );

  // Más de 5 minutos en segundo plano: al volver pide iniciar sesión
  VigilanteSesion().iniciar();

  runApp(const MyApp());
}

final supabase = Supabase.instance.client;

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navegadorApp,
      title: 'Modistapp',
      debugShowCheckedModeBanner: false,
      theme: temaModistapp(),
      // Restaura la sesión guardada (si no hay, muestra el login) mientras
      // se ve la pantalla de entrada con el logo
      home: const PuertaSplash(child: AuthGate()),
      routes: {
        // Tras cerrar sesión: vuelve a AuthGate, que muestra el login y
        // reacciona al iniciar sesión (LoginView solo ya no navega)
        '/login': (context) => const AuthGate(),
      },
    );
  }
}
