---
id: 2026-12-29-paridad-a-la-app-registros-2
status: backlog
priority: medium
area: "app, records"
created: 2026-12-29
updated: 2027-01-01
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift
  - Yala/App/Views/Favorites/FavoritesListView.swift
  - Yala/App/Views/Import/ImportIntroSheet.swift
  - Yala/App/Views/Transactions/NewTransactionView.swift
  - Yala/App/Views/Voice/VoiceRecordingView.swift
  - Yala/Utils/ImportFileReader.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Registros y captura (2 de 2)

**Qué gana la persona.** Hoy solo en la web: buscar dentro de Registros, filtrar transferencias, elegir columnas al importar, sumar en el monto.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-registros-2`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Qué de la web quieres también en el iPhone? Recomendación: empezar por importar eligiendo columnas y por el gasto por comercio, que son las que más resuelven.

## Arreglos

### La web deja elegir qué columna es cada dato; la app exige nombres fijos (REG-58, media)

- **En el iPhone:** El archivo tiene que llevar las columnas date, amount, currency, category y subcategory con esos nombres.
- **En la web:** Reconoce los nombres en varios idiomas, propone cada columna y deja cambiarla.
- **Ejemplo, y prueba de cierre:** Excel del banco con «Fecha», «Descripción» e «Importe»: la web lo lee; la app lo rechaza hasta cambiar los encabezados.
- **Arreglo:** Llevar a la app el paso «¿Qué columna es cada dato?».
- **Código iPhone:** `Yala/App/Views/Import/ImportIntroSheet.swift:421`, `Yala/Utils/ImportFileReader.swift:47`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:212`, `webapp/src/client/app/importarArchivo.ts:225`
- **Hecho el 30-dic-2026 (YAL-885):** Importar pregunta «¿Qué columna es cada dato?» con la propuesta puesta. Bastan la fecha y el monto; sin moneda vale la de la cuenta elegida. Capturas en `capturas/paridad4-importar-columnas/`. Crear una cuenta desde un archivo sigue con los nombres fijos: `2026-12-30-crear-cuenta-desde-el-archivo-del-banco`.

### Sumar y restar en el monto solo funciona en la web (NUEVO-15, baja)

- **En el iPhone:** El monto solo acepta un número.
- **En la web:** Puedes escribir «12+8.50» y se ve el resultado.
- **Ejemplo, y prueba de cierre:** «12+8.50»: la web guarda 20.50; la app no admite el signo.
- **Arreglo:** Admitir sumas y restas en el monto de la app.
- **Nota:** La calculadora de la app es la del saldo de una cuenta, no la de esta hoja.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1334-1391`
- **Código Web:** `webapp/src/client/app/importe.ts`, `webapp/src/client/app/Apuntar.tsx:330-331`, `webapp/src/client/app/Apuntar.tsx:602-606`

### «Registrar ahora» en un toque solo está en la web (NUEVO-36, baja)

- **En el iPhone:** Tocar un favorito rellena el formulario y hay que guardar.
- **En la web:** Los favoritos con monto y cuenta se registran directo desde la lista.
- **Ejemplo, y prueba de cierre:** Favorito «Pasaje» S/ 2.50: un toque en la web; en la app, tocarlo y luego «Guardar».
- **Arreglo:** Añadir la acción a la lista de la app.
- **Código iPhone:** `Yala/App/Views/Favorites/FavoritesListView.swift:199-206`
- **Código Web:** `webapp/src/client/app/Favoritos.tsx:277-291`, `webapp/src/client/app/Favoritos.tsx:371-384`

### Subir un audio ya grabado solo se puede en la web (NUEVO-49, baja)

- **En el iPhone:** Solo se graba en el momento.
- **En la web:** Además de grabar, hay un botón para subir un archivo de audio.
- **Ejemplo, y prueba de cierre:** Una nota de voz de WhatsApp con un gasto: la web la lee; la app, no.
- **Arreglo:** Añadir la opción de elegir un audio en la app.
- **Código iPhone:** `Yala/App/Views/Voice/VoiceRecordingView.swift:1064`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:460-473`

### Dictar la boleta entera o escribirla línea por línea solo está en la web (NUEVO-58, baja)

- **En el iPhone:** Parte de una foto o archivo; a mano solo se escribe el total, que se reparte por igual.
- **En la web:** Se puede dictar todo, escribirlo línea por línea, añadir líneas, corregir nombres e importes y elegir la moneda.
- **Arreglo:** Permitir en la app escribir o dictar la boleta por líneas.
- **Nota:** Leído en las vistas del flujo; no se probó en el teléfono.
- **Código iPhone:** `Yala/App/Views/Image/ImageSelectionView.swift:430-433`, `Yala/App/Views/DividirBoleta/DividirBoletaModel.swift:268-290`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:416-440`, `webapp/src/client/app/DividirBoleta.tsx:459-476`, `webapp/src/client/app/DividirBoleta.tsx:575-578`, `webapp/src/client/app/DividirBoleta.tsx:526-540`
- **Hecho el 1-ene-2027 (YAL-942):** al entrar se elige entre foto, dictar o escribir; los tres llegan a la misma lista, donde se agregan, corrigen y borran líneas y se elige la moneda. Capturas en `capturas/boleta-sin-foto-iphone/`.

## Qué queda (1-ene-2027)

REG-58 está implementado. NUEVO-49 está hecho (opción C, YAL-941: `tickets/done/2026-12-30-audio-ya-grabado-iphone.md`). NUEVO-15 (opción A) y NUEVO-36 (opción B) están hechos (YAL-940: `tickets/done/2026-12-30-monto-y-favorito-iphone.md`). NUEVO-58 está hecho (opción A, YAL-942: `tickets/done/2026-12-30-boleta-sin-foto-iphone.md`). Las propuestas: https://claude.ai/artifact/7aovhHYYKuUzvDG1bpucmz (privado).

- **NUEVO-15:** **hecho el 1-ene-2027.** Una fila con + y − sobre el teclado del iPhone.
- **NUEVO-36:** **hecho el 1-ene-2027.** Deslizar a la derecha un favorito completo muestra «Registrar», con «Deshacer».
- **NUEVO-49:** **hecho el 31-dic-2026.** «Elegir un audio» en la hoja de voz y recibir notas de voz desde «Compartir».
- **NUEVO-58:** **hecho el 1-ene-2027.** Al entrar se elige entre foto, dictar o escribir; los tres llegan a la misma lista de líneas.

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
