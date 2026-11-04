class SupabaseConfig {
  SupabaseConfig._();

  // Proyecto Supabase: xjnmqopvditzsyrihcyn
  static const String url = 'https://xjnmqopvditzsyrihcyn.supabase.co';

  // Dashboard -> Project Settings -> API Keys -> "Publishable key"
  // (o la "anon public" en la pestaña Legacy). Es pública por diseño:
  // la seguridad la dan las políticas RLS de supabase/migrations.
  // NUNCA poner aquí la secret key ni la service_role.
  static const String publishableKey = 'sb_publishable_TrrmYtGO3iZITPK11aFcVg_5CKGnYwD';

  // se necesita autenticacion nativa de google para android
  static const String googleWebClientId = 'YOUR_GOOGLE_WEB_CLIENT_ID';

  static const String googleApiKey = 'AIzaSyBaAtz6d96HFsIDVIarDd_UrmxyWKoA80A';
}
