---
id: 2026-12-29-paridad-ia-captura-sin-perder-nada
status: done
priority: high
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Leer con IA sin perder nada

**Qué gana la persona.** Lo que lees de una foto va a la Bandeja si cierras, y usa la cuenta de su moneda.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-ia-captura-sin-perder-nada`: ahí está cada diferencia con su captura.

## Arreglos

### Si no se entiende la cuenta, la web pone la primera de tu lista (NUEVO-40, alta)

- **En el iPhone:** Busca por el medio de pago o por la moneda; si no lo sabe, deja la cuenta vacía para que la elijas.
- **En la web:** Pone tu primera cuenta sin avisar que no la leyó, y «Guardar todos» la acepta.
- **Ejemplo, y prueba de cierre:** Foto de un recibo de 20 USD, con «Efectivo» en soles como primera cuenta y una sola cuenta en dólares: la app elige la de dólares; la web guarda 20 USD en «Efectivo».
- **Arreglo:** En la web, elegir la cuenta única de esa moneda y, si no, dejarla vacía y marcarla como pendiente.
- **Código iPhone:** `Yala/App/Views/Voice/VoiceRecordingView.swift:1387-1410`, `Yala/App/Services/DraftBuilder.swift:33-41`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:141-157`, `webapp/src/client/app/apuntar/CapturaIA.tsx:203`, `webapp/src/client/app/apuntar/CapturaIA.tsx:339`, `webapp/src/worker/ia.ts:858-866`

### Lo leído con IA se pierde en la web si cierras la hoja (NUEVO-41, media)

- **En el iPhone:** Al cerrar, lo que no guardaste queda en la Bandeja y te avisa.
- **En la web:** Desaparece sin preguntar, y habría que volver a leerlo.
- **Ejemplo, y prueba de cierre:** Una foto con 8 movimientos, guardas 3 y cierras: en la app los otros 5 están en la Bandeja; en la web no quedan en ningún sitio.
- **Arreglo:** Mandar a la Bandeja lo no guardado al cerrar, o al menos preguntar.
- **Código iPhone:** `Yala/App/Views/Image/ImageSelectionView.swift:2009-2030`, `Yala/App/Views/Voice/VoiceRecordingView.swift:1358-1374`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:210-215`, `webapp/src/client/app/Apuntar.tsx:468-487`

### La web no detecta movimientos repetidos al leer una foto (NUEVO-43, media)

- **En el iPhone:** Descarta lo que ya está pendiente en la Bandeja o sale repetido en las fotos leídas.
- **En la web:** Propone todo lo que lee.
- **Ejemplo, y prueba de cierre:** Una captura en la que el mismo cobro de S/ 35 del mismo día sale dos veces: la app deja uno; la web propone los dos.
- **Arreglo:** Aplicar la misma regla (monto, día y texto parecido) a lo leído en la web.
- **Código iPhone:** `Yala/App/Services/DraftDeduplicationService.swift:15-39`, `Yala/App/Views/Image/ImageSelectionView.swift:1699-1717`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:239-252`, `webapp/src/worker/ia.ts:924-951`

### La web usa menos pistas para proponer la categoría (NUEVO-44, media)

- **En el iPhone:** Si no la entiende, usa la que sueles dar a ese comercio.
- **En la web:** No recuerda tus comercios; en fotos solo reconoce 16 tipos de comercio, y un ingreso sale sin categoría.
- **Ejemplo, y prueba de cierre:** Siempre pones «Bodega Rosa» en Mercado: la app lo propone; la web puede dejarlo sin categoría.
- **Arreglo:** Buscar en el servidor la categoría habitual de esa descripción cuando la lectura no la traiga.
- **Código iPhone:** `Yala/App/Views/Voice/VoiceRecordingView.swift:1412-1430`
- **Código Web:** `webapp/src/worker/ia.ts:799-829`, `webapp/src/worker/ia.ts:934-954`

### En la web no se pueden cambiar las etiquetas ni la necesidad de lo leído (NUEVO-45, media)

- **En el iPhone:** Etiquetas, necesidad y el resto se cambian en la tarjeta o en «Detalles». Las etiquetas dichas que no existen se crean.
- **En la web:** Las etiquetas solo se leen, no se quitan ni añaden; no hay necesidad y las que no existen se ignoran.
- **Ejemplo, y prueba de cierre:** Dices «taxi 15 etiqueta trabajo» sin tener esa etiqueta: la app la crea; la web la ignora.
- **Arreglo:** Reusar en la tarjeta el selector de etiquetas y necesidad de Nuevo registro.
- **Código iPhone:** `Yala/App/Views/Voice/VoiceDraftReviewCard.swift`, `Yala/App/Views/Voice/VoiceRecordingView.swift:1432-1438`, `Yala/App/Views/Voice/VoiceRecordingView.swift:1559-1604`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:666-674`, `webapp/src/worker/ia.ts:875-884`

### La app aprende qué cuenta usar; la web no (NUEVO-47, media)

- **En el iPhone:** Reconoce los últimos 4 dígitos de la tarjeta, dice por qué eligió la cuenta y deja «Recordar» la regla.
- **En la web:** Solo pone la cuenta si la IA la propone y una palabra de su nombre aparece en lo leído. No usa tus reglas ni los últimos 4 dígitos.
- **Ejemplo, y prueba de cierre:** Un recibo con «VISA ****4821»: la app elige esa tarjeta si guardaste el número; la web, no.
- **Arreglo:** Usar en la web las mismas reglas y los últimos 4 dígitos de la cuenta.
- **Nota:** La web tiene reglas aparte para el correo del banco.
- **Código iPhone:** `Yala/App/Services/DraftBuilder.swift:109-137`, `Yala/App/Views/Voice/VoiceDraftReviewCard.swift`
- **Código Web:** `webapp/src/worker/ia.ts:854-866`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-854)

Los seis arreglos están en la web. La cuenta se elige por el nombre dicho, una regla tuya, los últimos 4 dígitos o por ser
la única en esa moneda; si no, queda vacía y pendiente. La tarjeta dice por qué la eligió y ofrece recordarlo. Los repetidos
se quitan con aviso, el comercio trae su categoría habitual, y las etiquetas y la necesidad se editan ahí mismo; una etiqueta
dicha que no existe se crea al guardar. Al cerrar, lo no guardado va a la Bandeja.

- El número de cuenta, las reglas y lo registrado se cruzan en el Worker: nunca llegan al modelo (hay una prueba que lo fija).
- Un movimiento sin monto no cabe en la Bandeja: la hoja avisa una vez antes de cerrarse sin él.
- Un borrador de la Bandeja no guarda etiquetas ni necesidad: al cerrar sin guardar, esas dos se pierden.

Pruebas: `webapp/test/paridad2-captura-boleta/captura.test.ts`.
