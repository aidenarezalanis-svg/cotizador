# iFix Cotizador — Flutter (MVP hackatón)

App móvil en Flutter + Firebase para cotizar un **diagnóstico** de equipo de imagenología. El flujo es:

1. Crear cuenta o iniciar sesión.
2. Abrir Cotizaciones y elegir Diagnóstico.
3. Elegir la modalidad del equipo.
4. Llenar el formulario: equipo, marca, modelo, falla, fotos, hospital y ubicación.
5. Ver la cotización automática.
6. Decidir si sigue o cancela.
7. Si sigue, capturar los datos de ingreso.

Correctivo, Preventivo, Refacciones, Póliza y Equipos aparecen en el menú como "Próximamente".

Es la conversión a Flutter de la versión React que generó Google AI Studio. Usa el mismo proyecto y la misma base de Firestore, con el mismo formato de datos.

## Setup (una sola vez)

```bash
# 1. Generar las carpetas de plataforma (no toca lib/)
flutter create --project-name ifix_cotizador --org com.ifix --platforms android,web .

# 2. Dependencias
flutter pub get

# 3. Conectar Firebase (reemplaza lib/firebase_options.dart)
npm install -g firebase-tools
dart pub global activate flutterfire_cli
firebase login        # con la cuenta que usaste en AI Studio
flutterfire configure --project=gen-lang-client-0077374205 --platforms=android,web

# 4. Subir las reglas de Firestore
firebase deploy --only firestore
```

Además, en Firebase Console ve a **Authentication → Sign-in method** y activa **Correo electrónico/contraseña**.

## Correr

```bash
flutter run            # celular o emulador Android
flutter run -d chrome  # web
flutter test           # pruebas del catálogo y del folio
```

- **Error de `minSdk`:** si Android lo marca, en `android/app/build.gradle(.kts)` pon `minSdk = 23`.
- **Conflicto de versiones de paquetes:** ejecuta `flutter pub upgrade --major-versions`.

## Dónde está cada cosa

| Archivo | Qué tiene |
| --- | --- |
| `lib/data/catalogo.dart` | Catálogo: 6 modalidades automáticas + Otro, precios de ejemplo, viáticos, IVA, vigencia y regla del folio. |
| `lib/services/firebase_service.dart` | Perfil, cotizaciones, consecutivo del folio y fotos. |
| `lib/screens/` | Pantallas: login, menú, modalidad, formulario, detalle, ingreso, folios y cuenta. |
| `lib/config.dart` | Id de la base de Firestore con nombre que creó AI Studio. |
| `firestore.rules` | Reglas de seguridad. |

## Folio

El folio se arma así: `[servicio][modalidad][siglas del hospital][DDMMYY]`, por ejemplo `DXTCCARG171226`.

- **Servicio:** DX (Diagnóstico). Ya están definidos MC, MP, RF, PZ y EQ para las demás secciones.
- **Modalidad:** MR, TC, MG, RX, MN, DE u OT.
- **Siglas:** inicial de hasta 4 palabras del nombre del hospital, sin artículos ni preposiciones. Por ejemplo, "Centro de Diagnóstico por Imagen" da CDI.
- **Repetidos:** si el mismo hospital pide otra cotización el mismo día, se agrega `-2`, `-3`... El número sale de un contador en Firestore, así que no se repite.

## Notas del MVP

- **Precios:** son de ejemplo (`catalogoPreciosDemo = true`). Hay que cambiarlos por los reales.
- **Fotos:** se guardan comprimidas dentro de la cotización en Firestore, máximo 3. No se usa Storage.
- **Verificación de correo:** las reglas no la exigen, para no frenar la demo. Para producción hay que volver a exigirla en `isVerifiedUser()`.
- **Correo con la cotización:** todavía no se envía. Va en el siguiente bloque.
