# Publicar el APK de Modistapp

Cada vez que se sube algo a `main`, GitHub Actions
([publicar_apk.yml](../.github/workflows/publicar_apk.yml)):

1. Compila un APK liviano de 64 bits (sirve para casi todos los celulares actuales).
2. Lo firma siempre con la misma llave y le sube el número de versión, para que
   cada versión nueva se instale **encima** de la anterior.
3. Reemplaza el archivo de Google Drive **conservando el mismo enlace**: quien lo
   abra siempre descarga la última versión.

La configuración se hace **una sola vez**.

---

## 1. Guardar una copia de la llave de firma

La llave está en `android/upload-keystore.jks` y su contraseña en
`android/key.properties`. **No se suben a Git.**

Guarda una copia de los dos archivos en un lugar privado (por ejemplo una carpeta
privada de tu Drive o un gestor de contraseñas). Si se pierden, las versiones
nuevas no se podrán instalar encima de las anteriores y todos tendrían que
desinstalar la app.

## 2. Crear el archivo en Google Drive

1. Sube a tu Drive el APK `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
   y cámbiale el nombre a **Modistapp.apk**.
2. Clic derecho → **Compartir** → Acceso general: **Cualquier persona con el enlace**
   (Lector) → **Copiar vínculo**.
3. Ese es el enlace para compartir. El **ID del archivo** es la parte entre
   `/d/` y `/view`:
   `https://drive.google.com/file/d/`**`1AbC...xyz`**`/view`

## 3. Crear la cuenta de servicio de Google Cloud

Es la "cuenta robot" con la que GitHub sube el APK a tu Drive.

1. Entra a <https://console.cloud.google.com> con la misma cuenta de Google del Drive.
2. Crea un proyecto (por ejemplo `modistapp-publicacion`).
3. **APIs y servicios → Biblioteca** → busca **Google Drive API** → **Habilitar**.
4. **IAM y administración → Cuentas de servicio → Crear cuenta de servicio**
   (nombre `publicador-apk`, sin roles) → **Listo**.
5. Abre la cuenta creada → **Claves → Agregar clave → Crear clave nueva → JSON**.
   Se descarga un archivo `.json`: guárdalo en privado, es una contraseña.
6. Copia el correo de la cuenta de servicio
   (`publicador-apk@<proyecto>.iam.gserviceaccount.com`).
7. En Drive, comparte **Modistapp.apk** con ese correo como **Editor**.

## 4. Agregar los secretos en GitHub

Lo hace quien administra el repositorio: **Settings → Secrets and variables →
Actions → New repository secret**.

| Secreto | Valor |
|---|---|
| `KEYSTORE_BASE64` | La llave en base64. En PowerShell, desde la carpeta del proyecto: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("android\upload-keystore.jks")) \| Set-Clipboard` (queda copiada; pégala). |
| `KEYSTORE_PASSWORD` | El valor de `storePassword` en `android/key.properties`. |
| `GDRIVE_CREDENCIALES` | Todo el contenido del archivo `.json` del paso 3. |
| `GDRIVE_FILE_ID` | El ID del archivo del paso 2. |

Pasa la llave y su contraseña por un canal privado, nunca por un grupo ni por el
repositorio.

## 5. Probarlo

Cuando estos cambios lleguen a `main`, en la pestaña **Actions** aparecerá
**Publicar APK**. También se puede lanzar a mano con **Run workflow**. Al terminar,
el enlace de Drive ya tiene la versión nueva. Cada ejecución guarda además el APK y
los símbolos (`build/symbols`, necesarios para leer errores de versiones ofuscadas)
durante 90 días.

---

## Cómo se instala (para compartir con cualquiera)

1. Abrir el enlace de Drive desde el celular → **Descargar**. Si Drive avisa que no
   puede analizar el archivo, tocar **Descargar de todas formas**.
2. Abrir el archivo descargado. Android pedirá permitir **instalar apps
   desconocidas** para el navegador o Drive: activar y volver.
3. Si aparece Play Protect, tocar **Más detalles → Instalar de todas formas**
   (pasa con todas las apps que no vienen de Play Store).

Para actualizar se repite lo mismo: la versión nueva se instala encima y no se
pierden datos.

**Una sola vez:** quien tenga instalada una versión anterior firmada con otra llave
(las que se instalaban por cable o compiladas en otro computador) debe
desinstalarla antes de instalar la del enlace.
