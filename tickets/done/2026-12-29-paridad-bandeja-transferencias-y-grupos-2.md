---
id: 2026-12-29-paridad-bandeja-transferencias-y-grupos-2
status: done
priority: medium
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
  - webapp/supabase/ (migración nueva)
---
# Paridad app y web: Bandeja: transferencias, grupos y etiquetas (2 de 2)

**Qué gana la persona.** Un pendiente se guarda como transferencia o se lleva a un grupo, con sus etiquetas y su necesidad.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-transferencias-y-grupos-2`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### La web no puede guardar un pendiente como transferencia entre cuentas (BAN-04, media)

- **En el iPhone:** El tipo ofrece Gasto, Ingreso y Transferencia; eliges la otra cuenta, y si llegaron las dos partes las junta.
- **En la web:** Solo Gasto o Ingreso. Uno que venía marcado como transferencia no se guarda tal cual: hay que cambiarle la categoría (queda como gasto o ingreso) o descartarlo y crear la transferencia aparte.
- **Ejemplo, y prueba de cierre:** Pasas S/ 500 de BCP a Ahorros y el correo del banco lo trae. Si lo guardas en la web como gasto, tus gastos suben S/ 500 que no gastaste.
- **Arreglo:** En la web: añadir Transferencia al tipo, con cuenta de origen y destino, y crear las dos partes en un solo guardado.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:510`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1860`, `Yala/App/Views/Inbox/InboxDraftRowView.swift:138`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:421`, `webapp/src/worker/escrituraBandeja.ts:166`, `webapp/src/worker/escrituraBandeja.ts:178`

### No se puede llevar un pendiente a un grupo desde la web (BAN-11, media)

- **En el iPhone:** El chip «Compartido» lo pasa a un grupo o a una persona, y desde ahí se crea un grupo nuevo.
- **En la web:** No hay forma de compartir un pendiente.
- **Ejemplo, y prueba de cierre:** Una cena de S/ 180 por Apple Pay que quieres dividir: en la web hay que descartarla y crearla a mano en el grupo.
- **Arreglo:** En la web: elegir grupo en el detalle y abrir el gasto de grupo ya relleno.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1195`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1494`, `Yala/App/Views/Inbox/InboxView.swift:212`
- **Código Web:** `(sin equivalente) webapp/src/client/app/BandejaDetalle.tsx:348`

### Las etiquetas de un pendiente no se pueden cambiar en la web (BAN-15, media)

- **En el iPhone:** Añades y quitas etiquetas antes de guardar.
- **En la web:** Las enseña, pero no se editan.
- **Arreglo:** En la web: selector de etiquetas en el formulario; el servidor ya las acepta.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1215`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:232`, `webapp/src/worker/escrituraBandeja.ts:287`

### No se puede elegir si el gasto es esencial u opcional en la web (BAN-16, media)

- **En el iPhone:** Al tener categoría, el detalle deja cambiar la necesidad del gasto.
- **En la web:** No aparece.
- **Arreglo:** En la web: añadir el selector de necesidad al detalle del pendiente. Nuevo registro de la web tampoco lo tiene, así que conviene hacer uno que sirva para los dos.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:814`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1754`
- **Código Web:** `(sin equivalente) webapp/src/client/app/BandejaDetalle.tsx:348`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (29-dic-2026)

Un pendiente se guarda como Transferencia con sus dos patas de una vez, y si la otra parte también está en la Bandeja se pregunta y se juntan (BAN-04). «Compartido» lo lleva a un grupo o a una persona con el gasto relleno, y deja crear el grupo desde ahí (BAN-11). El formulario tiene etiquetas (BAN-15) y necesidad, también en Nuevo registro (BAN-16). Lo fija `webapp/test/paridad2-bandeja/`. Transferencia y «Compartido» necesitan `web9_11_paridad_bandeja_grupos.sql` aplicado.
