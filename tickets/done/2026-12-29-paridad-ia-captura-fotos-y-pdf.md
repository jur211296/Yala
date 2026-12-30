---
id: 2026-12-29-paridad-ia-captura-fotos-y-pdf
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/client/i18n/areas/ia.ts
---
# Paridad app y web: Leer con IA: varias fotos y PDF

**Qué gana la persona.** Varias fotos a la vez, PDF y un fallo que se recupera.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-ia-captura-fotos-y-pdf`: ahí está cada diferencia con su captura.

## Arreglos

### La web lee una sola foto por vez y no acepta PDF (NUEVO-42, media)

- **En el iPhone:** Hasta 10 fotos a la vez, cámara, archivos y PDF, también con contraseña.
- **En la web:** Una imagen por lectura. No admite PDF.
- **Ejemplo, y prueba de cierre:** Un estado de cuenta en PDF de 4 páginas: en la app se lee entero; en la web hay que hacer capturas y leerlas una a una.
- **Arreglo:** Permitir varias imágenes y convertir las páginas del PDF en el navegador.
- **Nota:** Importar un estado de cuenta puede existir por otra pantalla de la web; no es de esta área.
- **Código iPhone:** `Yala/App/Logic/PDFPageImport.swift:18`, `Yala/App/Views/Image/ImageSelectionView.swift:440-476`, `Yala/App/Views/Image/ImageSelectionView.swift:585-640`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:428-437`, `webapp/src/worker/ia.ts:113-116`

### Revisar varios movimientos leídos es distinto (NUEVO-46, baja)

- **En el iPhone:** Marcas cuáles guardar, ves el total y se agrupan por día.
- **En la web:** «Guardar todos» o uno por uno, y descartar con la papelera; sin total.
- **Arreglo:** Mostrar el total y permitir marcar cuáles guardar.
- **Código iPhone:** `Yala/App/Views/Voice/MultiDraftReviewList.swift`, `Yala/App/Views/Image/ImageSelectionView.swift:860-930`, `Yala/App/Views/Image/ImageSelectionView.swift:1903`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:492-520`

### Dictar funciona distinto (NUEVO-48, baja)

- **En el iPhone:** Ves el texto mientras hablas y «Otra vez» añade a lo ya dicho.
- **En la web:** El texto sale al terminar, corta a los 2 minutos y «Empezar de nuevo» descarta lo anterior.
- **Arreglo:** Hacer que otra grabación sume a lo leído y avisar del límite de 2 minutos.
- **Código iPhone:** `Yala/App/Views/Voice/VoiceRecordingView.swift:416`, `Yala/App/Views/Voice/VoiceRecordingView.swift:1064`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:49-50`, `webapp/src/client/app/apuntar/CapturaIA.tsx:281-309`, `webapp/src/client/app/apuntar/CapturaIA.tsx:484-488`, `webapp/src/client/app/apuntar/CapturaIA.tsx:523-526`

### Escribir una frase para que la IA la registre va por sitios distintos (NUEVO-50, baja)

- **En el iPhone:** Se escribe en el chat de Yala IA.
- **En la web:** Tiene su propio modo «Escribir» en Nuevo registro.
- **Arreglo:** Ninguno imprescindible.
- **Código iPhone:** `Yala/App/Views/Shared/FABStackView.swift:84-101`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:511-514`, `webapp/src/client/app/apuntar/CapturaIA.tsx:403-420`

### Los fallos al leer se recuperan distinto (NUEVO-51, baja)

- **En el iPhone:** Dice qué fotos fallaron y deja reintentar solo esas.
- **En la web:** Un aviso general; hay que volver a tocar el botón de leer. Las fotos HEIC no abren en Chrome.
- **Arreglo:** Explicar en el aviso que el formato HEIC no se puede abrir y cómo convertirlo.
- **Código iPhone:** `Yala/App/Views/Image/ImageSelectionView.swift:985-1048`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:245-251`, `webapp/src/client/app/apuntar/CapturaIA.tsx:73-77`, `webapp/src/client/app/apuntar/CapturaIA.tsx:255-265`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-867)

Se leen hasta 10 fotos o páginas a la vez; un PDF de 4 páginas se lee entero y uno con contraseña la pide sin que salga del navegador. Al revisar hay
marcas, total de lo marcado y bloques por día. Otra frase, foto o audio se suma a lo leído, y la grabación avisa antes de los 2 minutos. Si falla
alguna foto se dice cuántas y se reintentan solo esas; un HEIC que el navegador no abre explica cómo convertirlo. NUEVO-50 no pedía cambios.

**Aparte.** Grabar no funciona hoy en la web, porque la propia web bloquea el micrófono: `2026-12-30-web-bloquea-su-propio-microfono.md`. Subir un audio sí.

Pruebas: `webapp/test/paridad3-nuevo-registro/`. Capturas: `capturas/2026-12-30-paridad3-nuevo-registro/`.
