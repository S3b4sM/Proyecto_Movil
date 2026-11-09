# Modistapp 

**Modistapp** es una aplicación móvil multiplataforma desarrollada en **Flutter** con un backend gestionado en **Supabase**. Está diseñada para modernizar y centralizar la gestión operativa de sastrerías y talleres de confección, ofreciendo una experiencia conectada tanto para el personal del taller como para los clientes.

## Características Principales

*   **Arquitectura Multitenant:** Aislamiento total de datos por taller. Un cliente puede interactuar con múltiples sastrerías, pero cada negocio solo tiene acceso a su propia información operativa.
*   **Gestión de Roles:** Sistema de permisos estricto (RLS) gestionado desde la base de datos para Administradores, Recepcionistas, Sastres y Clientes.
*   **Fichas Anatómicas Dinámicas:** Registro de medidas corporales personalizadas almacenadas mediante esquemas JSONB, adaptables al tipo de prenda.
*   **Seguimiento de Pedidos:** Máquina de estados para el control de confección (Pendiente, En proceso, Terminado, Entregado) visible en tiempo real.
*   **Módulo Financiero e Inventario:** Control de ingresos, abonos, pagos finales, registro de egresos y alertas de stock de materiales.

## Stack Tecnológico

*   **Frontend:** [Flutter](https://flutter.dev/) (Dart)
*   **Backend as a Service:** [Supabase](https://supabase.com/)
*   **Base de Datos:** PostgreSQL 
*   **Autenticación:** Supabase Auth 

---

## Guía de Instalación y Despliegue

### Requisitos Previos
1.  [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado en tu máquina local.
2.  Un entorno de desarrollo configurado (Visual Studio Code o Android Studio).
3.  Una cuenta activa en Supabase con el esquema SQL del proyecto ya ejecutado.

### 1. Clonar el repositorio
```bash
git clone https://github.com/S3b4sM/Proyecto_Movil.git
cd Proyecto_Movil
```

### 2. Instalar dependencias
Descarga todos los paquetes necesarios definidos en el `pubspec.yaml`:
```bash
flutter pub get
```

### 3. Configurar las variables de entorno (Supabase)
Para que la aplicación se comunique con la base de datos, debes configurar tus credenciales. 
Navega al archivo `lib/core/supabase_config.dart` y reemplaza los valores con la URL y la llave pública anónima de tu proyecto de Supabase:
```dart
class SupabaseConfig {
  static const String url = 'TU_SUPABASE_PROJECT_URL';
  static const String anonKey = 'TU_SUPABASE_ANON_KEY';
}
```
*(Nunca subas tus llaves secretas de servicio o variables de producción públicas a GitHub).*

### 4. Ejecutar en entorno de desarrollo
Conecta un emulador o un dispositivo físico y ejecuta:
```bash
flutter run
```

---

## Compilación para Producción

Para generar los archivos instalables y distribuir la aplicación a usuarios reales o subirla a las tiendas oficiales, utiliza los siguientes comandos:

**Para Android (Pruebas manuales):**
Genera un archivo APK que puedes instalar directamente en cualquier teléfono Android.
```bash
flutter build apk --release
```
*Ruta de salida:* `build/app/outputs/flutter-apk/app-release.apk`

Si Windows bloquea `font-subset.exe` al compilar, puedes conservar las fuentes
de iconos completas con `flutter build apk --release --no-tree-shake-icons`.

La compilación release carga `android/app/proguard-rules.pro`. Esta regla conserva
el constructor de `WorkDatabase_Impl`, que Room instancia por reflexión al
inicializar WorkManager. Sin él, R8 puede eliminarlo y Android cierra la app antes
de mostrar la primera pantalla. Al cambiar esta configuración, comprobar siempre
el APK release en un teléfono físico, no solo la versión debug.

**Para Android (Google Play Store):**
Genera el paquete optimizado requerido por Google para subir la app a la consola de desarrolladores.
```bash
flutter build appbundle
```
*Ruta de salida:* `build/app/outputs/bundle/release/app-release.aab`

**Para iOS (App Store):**
*(Requiere macOS y Xcode instalado)*
```bash
flutter build ipa
```

---
*Desarrollado para optimizar la industria de la confección a medida.*
