---
id: 2026-12-29-paridad-nuevo-registro-limites
status: done
priority: low
area: "web, accounts, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Favoritos.tsx
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/i18n/areas/apuntar.ts
  - webapp/src/worker/escrituraFavoritos.ts
  - webapp/src/worker/escrituraMovimientos.ts
---
# Paridad app y web: Nuevo registro: los mismos límites y nombres

**Qué gana la persona.** Fechas, hora, monto máximo, largo del texto y rótulos iguales.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-nuevo-registro-limites`: ahí está cada diferencia con su captura.

## Arreglos

### La hora de un registro de otro día no es la misma (NUEVO-19, baja)

- **En el iPhone:** «Ayer» conserva la hora de este momento.
- **En la web:** Cualquier día que no sea hoy se guarda a mediodía.
- **Ejemplo, y prueba de cierre:** A las 20:00 registras un gasto de ayer: app, ayer 20:00; web, ayer 12:00. En la lista de ese día cambia el orden.
- **Arreglo:** Usar la hora actual en la web también para otros días.
- **Código iPhone:** `Yala/App/Views/Transactions/Components/DatePickerSheet.swift:138-234`
- **Código Web:** `webapp/src/worker/escrituraMovimientos.ts:299-303`

### La web no acepta fechas de hace más de 10 años (NUEVO-20, baja)

- **En el iPhone:** No hay límite hacia atrás.
- **En la web:** Rechaza lo anterior a unos 10 años con «Elige una fecha de hasta mañana», que no explica el motivo.
- **Ejemplo, y prueba de cierre:** Un registro del 1 de enero de 2015: la app lo guarda; la web lo rechaza.
- **Arreglo:** Quitar el límite o decir el motivo real en el mensaje.
- **Código iPhone:** `Yala/App/Views/Transactions/Components/DatePickerSheet.swift:99`, `Yala/App/ViewModels/NewTransactionViewModel.swift:991-1000`
- **Código Web:** `webapp/src/worker/escrituraMovimientos.ts:286-288`, `webapp/src/client/i18n/areas/apuntar.ts:57`

### La descripción en la web tiene un tope de 120 caracteres (NUEVO-22, baja)

- **En el iPhone:** No hay tope a la vista en la descripción.
- **En la web:** Corta en 120. Un favorito admite 500, y si tiene más de 120 no se puede registrar.
- **Ejemplo, y prueba de cierre:** Favorito con una descripción de 200 caracteres: «Registrar ahora» responde «La nota es demasiado larga.»
- **Arreglo:** Subir el tope del registro a 500, como el del favorito.
- **Nota:** Leído en el código (escrituraMovimientos:100 rechaza lo que pasa de 120); no se ejecutó.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1922-2051`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:633`, `webapp/src/worker/escrituraMovimientos.ts:42`, `webapp/src/worker/escrituraFavoritos.ts:27`, `webapp/src/client/app/Favoritos.tsx:637`, `webapp/src/client/app/api.ts:189`

### Títulos y rótulos distintos para lo mismo (NUEVO-27, baja)

- **En el iPhone:** «Cuenta origen» y «Cuenta destino»; la pregunta del monto a la vista; «Agregar otro»; «Guardar S/ 45.50».
- **En la web:** «De la cuenta» y «A la cuenta»; la pregunta solo la oye un lector de pantalla; «Guardar y registrar otro»; «Guardar».
- **Arreglo:** Igualar los textos a los de la app.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:930`, `Yala/App/Views/Transactions/NewTransactionView.swift:1154`, `Yala/App/Views/Transactions/NewTransactionView.swift:2082-2163`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:561-563`, `webapp/src/client/i18n/areas/apuntar.ts:28-37`

### El monto máximo no es el mismo (NUEVO-33, baja)

- **En el iPhone:** Hasta 999,999,999.
- **En la web:** Hasta 1,000,000,000.
- **Ejemplo, y prueba de cierre:** 1,000,000,000 exactos: la web lo guarda; en la app «Guardar» sigue apagado.
- **Arreglo:** Poner el mismo tope en la web.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:464-466`
- **Código Web:** `webapp/src/worker/escrituraMovimientos.ts:43`

### Cerrar el editor de favoritos en la web pierde lo escrito sin preguntar (NUEVO-39, baja)

- **En el iPhone:** El asistente pregunta antes de salir con cambios.
- **En la web:** La X y «Cancelar» cierran sin aviso.
- **Arreglo:** Preguntar si hay cambios, igual que en Nuevo registro.
- **Código iPhone:** `Yala/App/Views/Favorites/AsistenteFavorito/AsistenteFavoritoView.swift`
- **Código Web:** `webapp/src/client/app/Favoritos.tsx:558-563`, `webapp/src/client/app/Favoritos.tsx:652-654`

### La web cierra sin avisar que pierdes lo escrito (CTA-45, baja)

- **En el iPhone:** Pregunta si descartar los cambios.
- **En la web:** Cancelar o la ✕ cierran y se pierde.
- **Arreglo:** Avisar si hay cambios sin guardar.
- **Nota:** Pasa igual en categorías, subcategorías y etiquetas.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormComponents.swift:146`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:666`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-867)

Un registro de otro día lleva la hora de ahora; se guardan fechas desde 1900 (el 1 de enero de 2015 vale), 500 letras de descripción y hasta
999,999,999. Los rótulos son los de la app. El editor de favoritos y los formularios de cuenta, categoría, subcategoría y etiqueta preguntan antes de
descartar.

Pruebas: `webapp/test/paridad3-nuevo-registro/`. Capturas: `capturas/2026-12-30-paridad3-nuevo-registro/`.
