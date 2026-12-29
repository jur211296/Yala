---
id: 2026-12-29-paridad-bandeja-guardar-sin-fallos-2
status: done
priority: medium
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
  - webapp/supabase/ (migración nueva)
---
# Paridad app y web: Bandeja: guardar no falla ni duplica (2 de 2)

**Qué gana la persona.** Los pendientes de un pago planificado se guardan, y la web avisa si un gasto ya está antes de guardarlo dos veces.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-guardar-sin-fallos-2`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### La web no pregunta si dos pendientes son el mismo gasto (BAN-09, media)

- **En el iPhone:** «¿Es el mismo gasto?» con «Es el mismo» y «Son distintos»; lo unido se puede volver a separar.
- **En la web:** Los enseña sueltos. De uno ya unido solo dice por dónde llegó, y no se puede separar.
- **Ejemplo, y prueba de cierre:** Un café de S/ 12 llega por Apple Pay y por correo: la app los junta con un toque; en la web quedan dos y puedes guardar los dos.
- **Arreglo:** En la web: la misma tarjeta con las dos opciones y «Separar».
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:1156`, `Yala/App/ViewModels/InboxViewModel.swift:142`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1417`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:85`, `(sin equivalente) webapp/src/client/app/Bandeja.tsx:313`

### La web no pregunta si un gasto es tu pago planificado (BAN-10, media)

- **En el iPhone:** «¿Es tu pago «Netflix»?» con Sí o No, y al enlazarlo enseña el monto estimado de antes.
- **En la web:** No lo pregunta ni enseña el estimado.
- **Ejemplo, y prueba de cierre:** Llega Netflix S/ 44.90 y tienes ese pago planificado: en la web lo guardas suelto y el pago sigue pendiente.
- **Arreglo:** En la web: la misma pregunta, enlazando el pendiente con el pago.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:1123`, `Yala/App/Views/Inbox/InboxDraftRowView.swift:210`
- **Código Web:** `(sin equivalente) webapp/src/client/app/Bandeja.tsx:313`

### La web no elimina un pendiente para siempre (BAN-12, media)

- **En el iPhone:** «Eliminar para siempre» en la fila, en el detalle y en bloque.
- **En la web:** Solo «Descartar», que lo deja en Archivados.
- **Arreglo:** En la web: «Eliminar para siempre» en Archivados, con confirmación.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:584`, `Yala/App/Views/Inbox/InboxView.swift:1271`
- **Código Web:** `(sin equivalente) webapp/src/worker/escrituraBandeja.ts:149`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-821)

- **BAN-09.** «¿Es el mismo gasto?» con «Es el mismo» y «Son distintos», y «Separar» en el detalle de uno unido.
- **BAN-10.** «¿Es tu pago «Netflix»?» enlaza el cargo con el pago planificado; la fila enseña el estimado de antes.
- **BAN-12.** «Eliminar para siempre» en Archivados, en el detalle y en bloque, con confirmación.

Necesita `webapp/supabase/web9_01_paridad_bandeja.sql` en staging y producción; sin él no salen las preguntas ni las acciones de Archivados. Pruebas: `webapp/test/paridad-bandeja/`.
