---
id: 2026-12-17-web-app-ia-3-captura-inteligente
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-580
source: encargo 2026-12-17-web-app-ia-3-captura-inteligente (parte 8 de 9 de Yala web: apuntar con IA)
---
# Yala web IA 8/9: apuntar con IA por texto, foto o boleta y voz

En la hoja «Nuevo registro» de la web, «Apuntar con IA» deja escribir una frase, subir una foto o boleta o grabar una
nota de voz. La IA propone uno o varios movimientos; la persona los revisa y los guarda directo en la nube.

## Qué quedó

- **Worker** (`webapp/src/worker/ia.ts`, tres líneas de `RUTAS_DE_IA`; `app.ts` sin cambios):
  - `POST /api/ia/captura/texto` `{ texto, idioma, zona }` (1–1000 caracteres) → `text.parse`.
  - `POST /api/ia/captura/foto` `{ imagen: "data:image/…;base64", idioma, zona }` → `photo.read`. JPEG, PNG o WebP con la
    firma de bytes comprobada; hasta 4 MB decodificados (413 si pasa).
  - `POST /api/ia/captura/voz`, `multipart/form-data` (`audio` + `idioma`, `zona`) o audio crudo, hasta 10 MB y en un
    formato que la transcripción acepte → `voice.transcribe` y luego `text.parse`. Una sola cuota de nota
    (`notePairing`: el mismo cubo de cuenta en las dos llamadas). Sin palabras, no se lee.
  - Las tres devuelven `{ origen, propuestas, transcripcion?, etiquetas }`. Cada propuesta: tipo, importe en positivo
    (o `null`), divisa de la lista de la app, fecha válida y no futura, descripción, y cuenta, subcategoría y etiquetas
    como ids. El catálogo viaja por nombre (nunca saldos ni ids). La cuenta de la IA solo vale si una palabra de su
    nombre está escrita en el pago o en la frase. En la foto, la subcategoría sale del tipo de comercio solo en los tipos
    sin duda (súper, restaurante, farmacia, combustible…).
  - La puerta acepta ahora audio en `multipart/form-data` además del crudo (`leerCuerpoDeIA`).
- **Página**: `apuntar/CapturaIA.tsx` dentro de `Apuntar.tsx` (solo en un registro nuevo). Foto reducida a 1536 px en
  JPEG en el navegador; voz con `MediaRecorder` hasta 2 min o un audio subido. Tarjetas editables (tipo, divisa, monto,
  día, descripción, cuenta, categoría, etiquetas) con «Guardar» y «Guardar todos» por `crearMovimiento`. Avisos de Pro,
  prueba agotada, cupo del día y de ráfaga, archivo grande y formato. Textos en `i18n/areas/ia.ts` (`tCaptura`, 16 idiomas).
- **Pruebas**: `webapp/test/ia/captura.test.ts` con gateway simulado. Mutante de la regla de la cuenta: 2 rojos.

## Fuera

- Sin despliegue ni llamadas reales a proveedores. Lo de Dan: desplegar el Worker de la web cuando toque (sin SQL nuevo).
- El banco de comercios del iPhone (`VisionMerchantKind.fromCatalog`) no existe en la web: la categoría de la foto se
  queda vacía fuera de los tipos sin duda.
