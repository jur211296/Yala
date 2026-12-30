---
id: 2026-12-29-paridad-nuevo-registro-remates-1
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/Shell.tsx
  - webapp/src/client/i18n/areas/apuntar.ts
---
# Paridad app y web: Nuevo registro: avisos y atajos (1 de 2)

**Qué gana la persona.** Pregunta antes de perder lo escrito, dice qué falta y entiende palabras del día a día.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-nuevo-registro-remates-1`: ahí está cada diferencia con su captura.

## Arreglos

### La web cierra la hoja sin preguntar y pierde lo escrito (NUEVO-17, media)

- **En el iPhone:** Al cerrar con algo escrito, pregunta; y si iOS cierra la app, recupera el registro a medias con «Empezar de cero».
- **En la web:** La X o tocar fuera cierra sin aviso y lo escrito no se recupera.
- **Ejemplo, y prueba de cierre:** Escribes monto, descripción y categoría y tocas la X por error: en la app sigues donde estabas; en la web empiezas de nuevo.
- **Arreglo:** Preguntar antes de cerrar con cambios y guardar el borrador en el navegador.
- **Nota:** El borrador recuperado de la app caduca a las 24 h según las reglas del proyecto.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:2838-2845`, `Yala/App/Views/Transactions/NewTransactionView.swift:2728-2815`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:468`, `webapp/src/client/app/Apuntar.tsx:502`

### Después de guardar, la web solo muestra un aviso corto (NUEVO-18, media)

- **En el iPhone:** Pantalla de éxito con el resumen y «Editar», «Favorito», «Recurrente» y «Registrar otro»; algunos guardados ofrecen «Deshacer».
- **En la web:** Un aviso «Registro guardado» de 2.8 segundos, sin acciones.
- **Ejemplo, y prueba de cierre:** Te equivocaste en el monto: en la app tocas «Editar» ahí mismo; en la web hay que buscar el registro.
- **Arreglo:** Añadir al aviso web «Editar» y «Deshacer», y alargar su duración.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:465-525`, `Yala/App/Views/Transactions/NewTransactionView.swift:2386-2430`, `Yala/App/Views/Transactions/SavedRecordNotice.swift:55`
- **Código Web:** `webapp/src/client/app/Shell.tsx:441-442`, `webapp/src/client/app/Shell.tsx:801-814`

### Los atajos «#», «!» y «@» al escribir la descripción solo están en la app (NUEVO-16, baja)

- **En el iPhone:** Escribir «#», «!» o «@» en la descripción propone opciones para completar el registro.
- **En la web:** Se guardan como texto normal.
- **Arreglo:** Añadir los mismos atajos en la descripción web cuando existan etiquetas y necesidad.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1206-1244`, `Yala/App/Views/Transactions/NewTransactionView.swift:1922-2051`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:626-644`

### La app explica qué hacer con un pago futuro; la web no (NUEVO-21, baja)

- **En el iPhone:** El calendario dice que los días futuros van en Pagos planificados y lleva allí.
- **En la web:** El calendario no deja elegir días futuros y no dice por qué.
- **Arreglo:** Añadir la nota con el enlace a Pagos bajo la fecha.
- **Código iPhone:** `Yala/App/Views/Transactions/Components/DatePickerSheet.swift:138-234`, `Yala/App/Views/Transactions/NewTransactionView.swift:807-814`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:656-665`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-867)

Cerrar con algo escrito pregunta, y lo que quedó a medias se recupera durante 24 horas en ese navegador, con «Empezar de cero». El aviso al guardar
dura 8 segundos, se detiene al señalarlo y deja editar o deshacer. «#», «!» y «@» proponen etiquetas, categorías y cuentas. Al elegir otro día, una
nota explica qué hacer con un pago futuro y lleva a Pagos planificados.

Pruebas: `webapp/test/paridad3-nuevo-registro/`. Capturas: `capturas/2026-12-30-paridad3-nuevo-registro/`.
