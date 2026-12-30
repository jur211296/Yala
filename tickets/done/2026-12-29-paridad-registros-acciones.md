---
id: 2026-12-29-paridad-registros-acciones
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/FilaRegistro.tsx
  - webapp/src/client/app/GastoGrupo.tsx
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/Shell.tsx
---
# Paridad app y web: Registros: duplicar, repetir y pasar a un grupo

**Qué gana la persona.** El menú de cada registro ofrece lo mismo que en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-acciones`: ahí está cada diferencia con su captura.

## Arreglos

### Falta «Duplicar» un registro en la web (REG-12, media)

- **En el iPhone:** El detalle, el menú de la fila y Buscar ofrecen «Duplicar»: abre un registro nuevo con los mismos datos y fecha de hoy.
- **En la web:** El detalle solo ofrece «Editar» y «Eliminar».
- **Arreglo:** Botón «Duplicar» que abra Nuevo registro relleno, con fecha de hoy.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:314`, `Yala/App/Views/Records/Components/RecordRowContextMenu.swift:168`, `Yala/App/Views/Transactions/NewTransactionView.swift:1000-1066`
- **Código Web:** `webapp/src/client/app/Registros.tsx:725`, `webapp/src/client/app/Registros.tsx:725-786`

### Falta «Hacer recurrente» desde un registro en la web (REG-13, media)

- **En el iPhone:** Desde el detalle o el menú de la fila se crea un pago planificado con los datos del registro.
- **En la web:** No está; hay que ir a Pagos y escribirlo todo otra vez.
- **Arreglo:** Botón que abra el formulario de pago planificado relleno.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:330`, `Yala/App/Views/Records/Components/RecordRowContextMenu.swift:174`, `Yala/App/Views/Records/Components/RecordRowContextMenu.swift:175`, `Yala/App/Views/Records/TransactionDetailSheet.swift:153`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:40-114`, `Yala/App/Views/Planning/PagosRecurrentes/RecurringFromRecordSheet.swift:150`, `Yala/App/Views/Transactions/NewTransactionView.swift:2952-3048`, `Yala/App/Views/Transactions/RecurringQuickSheet.swift`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift`
- **Código Web:** `webapp/src/client/app/Registros.tsx:725`, `webapp/src/client/app/PagoDetalle.tsx:291`, `webapp/src/client/app/FilaRegistro.tsx:140-170`, `webapp/src/client/app/Pagos.tsx:386`, `webapp/src/client/app/PagoDetalle.tsx:282-315`, `webapp/src/client/app/Registros.tsx:725-786`, `webapp/src/client/app/Shell.tsx:801-814`

### No se puede pasar un registro personal a un grupo desde la web (REG-19, media)

- **En el iPhone:** Al editar un gasto, «Compartido» lo convierte en gasto de un grupo o de una persona.
- **En la web:** No existe.
- **Arreglo:** Acción «Compartido» en la hoja de editar que abra el gasto de grupo relleno y borre el personal al guardar.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1494`, `Yala/App/Views/Transactions/NewTransactionView.swift:1642`, `Yala/Services/Groups/GroupExpenseService.swift:343`, `Yala/App/Views/Groups/GroupExpenseFormView.swift:259`, `Yala/App/Views/Transactions/NewTransactionView.swift:1591`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:502`, `webapp/src/client/app/Registros.tsx:733`

### Falta «Partir tu parte» en la web (REG-20, media)

- **En el iPhone:** En un gasto de grupo, tu parte se puede repartir en varias categorías desde el detalle.
- **En la web:** No existe.
- **Arreglo:** Portar la hoja de partir tu parte.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:676`, `Yala/App/Views/Groups/SplitLines/GroupSplitLinesSheet.swift:1`, `Yala/App/Views/Groups/GroupExpenseSuccessView.swift:112`
- **Código Web:** `webapp/src/client/app/FilaRegistro.tsx:191`, `webapp/src/worker/lecturas/registros.ts:699`

### Falta el menú de la fila en la web, con «Cambiar categoría» rápido (REG-21, baja)

- **En el iPhone:** Mantener pulsada una fila ofrece Editar, Duplicar, Hacer recurrente, Cambiar categoría (con Deshacer) y Eliminar.
- **En la web:** La fila solo se puede tocar para abrir el detalle.
- **Ejemplo, y prueba de cierre:** Corregir la categoría de un registro: dos toques en la app; en la web, abrir, Editar, elegir y guardar.
- **Arreglo:** Menú con clic derecho y botón «⋯» en la fila.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordRowContextMenu.swift:161`, `Yala/App/ViewModels/RecordsViewModel.swift:1141`
- **Código Web:** `webapp/src/client/app/FilaRegistro.tsx:94`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-850)

- **REG-21.** Cada fila tiene su menú, con clic derecho y con «⋯»: Editar, Duplicar, Hacer recurrente, Cambiar categoría y Eliminar.
  La categoría se cambia en dos toques y el aviso trae «Deshacer».
- **REG-12.** «Duplicar» está en el menú, en el detalle y en Buscar. Abre el registro nuevo relleno, con la fecha de hoy.
- **REG-13.** «Hacer recurrente» abre el pago planificado relleno y deja el registro como su primer pago. Si ya hay un pago parecido, ofrece
  unirlo a ese.
- **REG-19.** «Compartido», en la hoja de editar, abre el gasto del grupo relleno. **Cambia lo que decía el arreglo:** el registro no se borra,
  queda enlazado al gasto del grupo con su cuenta, su nota y sus etiquetas, como hace el iPhone; borrarlo lo habría duplicado o perdido.
- **REG-20.** «Partir tu parte» reparte lo tuyo en varias categorías o en recargas a tus cuentas, y se ve igual en el iPhone.
- **De paso:** «Tu parte» del detalle no sumaba las recargas (salía 10 en vez de 510).
- REG-19 y REG-20 necesitan `webapp/supabase/web9_10_paridad_registros_acciones.sql` y REG-19, además, el gateway. Sin eso no escriben nada:
  «Compartido» dice que todavía no se puede y «Partir tu parte» no sale.
