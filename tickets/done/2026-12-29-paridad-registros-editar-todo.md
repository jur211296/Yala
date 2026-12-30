---
id: 2026-12-29-paridad-registros-editar-todo
status: done
priority: high
area: "web, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/FilaRegistro.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/worker/escrituraMovimientos.ts
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Registros: editar todo lo que tiene un registro

**Qué gana la persona.** Etiquetas, necesidad, tu parte y las transferencias se cambian también en la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-editar-todo`: ahí está cada diferencia con su captura.

## Arreglos

### Al editar en la web no se pueden cambiar las etiquetas, la necesidad ni «Mi parte» (REG-15, alta)

- **En el iPhone:** Editar permite cambiar todo: también las etiquetas, la necesidad y el reparto de «Mi parte».
- **En la web:** La hoja de editar solo tiene monto, moneda, descripción, fecha, categoría y cuenta.
- **Ejemplo, y prueba de cierre:** Registro con la etiqueta «viaje» puesta por error: en la web no hay forma de quitarla.
- **Arreglo:** Añadir etiquetas y necesidad a la hoja de editar; «Mi parte», en una segunda entrega.
- **Nota:** El servidor ya admite cambiar etiquetas; falta el selector en la hoja. Si cambias el monto de un registro con «Mi parte», las dos dejan guardado el reparto anterior; la app al menos lo enseña atenuado mientras editas y la web no lo enseña.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1268`, `Yala/App/Views/Transactions/NewTransactionView.swift:1273`, `Yala/App/ViewModels/NewTransactionViewModel.swift:1346`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:18`, `webapp/src/client/app/Apuntar.tsx:399`, `webapp/src/worker/escrituraMovimientos.ts:516`

### Un registro de grupo no se puede clasificar desde la web (REG-17, alta)

- **En el iPhone:** En un gasto de grupo se pueden cambiar la cuenta (si pagaste tú), la categoría y las etiquetas.
- **En la web:** No hay botones: solo el texto «Para borrarlo, hazlo desde el grupo.»
- **Ejemplo, y prueba de cierre:** Gasto de grupo sin categoría, con el círculo rosa «!»: en la app se clasifica al tocarlo; en la web se queda sin clasificar.
- **Arreglo:** Permitir cambiar categoría, etiquetas y cuenta con las mismas reglas de la app.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:270`, `Yala/App/Views/Transactions/NewTransactionView.swift:280`
- **Código Web:** `webapp/src/client/app/Registros.tsx:733`, `webapp/src/worker/escrituraMovimientos.ts:417`

### De una transferencia, la web solo deja cambiar la nota y la fecha (REG-16, media)

- **En el iPhone:** Se pueden cambiar el monto, las dos cuentas, la fecha, la nota y las etiquetas.
- **En la web:** Monto y cuentas se ven pero no se tocan. Si alguna de las dos cuentas está en otra moneda, tampoco la fecha.
- **Ejemplo, y prueba de cierre:** Transferencia de S/ 500.00 que era de S/ 550.00: en la web hay que borrarla y crearla de nuevo.
- **Arreglo:** Permitir editar monto y cuentas actualizando las dos patas en una sola operación.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:1221`, `Yala/App/ViewModels/NewTransactionViewModel.swift:1202-1268`
- **Código Web:** `webapp/src/worker/escrituraMovimientos.ts:433`, `webapp/src/worker/escrituraMovimientos.ts:452`, `webapp/src/client/app/Apuntar.tsx:159`, `webapp/src/client/app/Apuntar.tsx:391-397`, `webapp/src/worker/escrituraMovimientos.ts:418-523`, `webapp/src/client/i18n/areas/apuntar.ts:44`

### Un ajuste de saldo no se puede editar en la web (REG-18, baja)

- **En el iPhone:** El detalle ofrece Editar.
- **En la web:** Solo se puede eliminar.
- **Arreglo:** Permitir al menos la nota, la fecha y el monto.
- **Nota:** Falta mirar en el simulador qué campos deja tocar la app en un ajuste.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordRowContextMenu.swift:161`, `Yala/App/Logic/KeyboardCommandLogic.swift:91`
- **Código Web:** `webapp/src/client/app/Registros.tsx:734`, `webapp/src/worker/escrituraMovimientos.ts:420`

### El detalle de la web no dice de qué grupo viene el gasto (REG-45, baja)

- **En el iPhone:** Una fila «Grupo» con su nombre.
- **En la web:** Dice «gasto de grupo», sin nombre ni enlace.
- **Arreglo:** Devolver el nombre del grupo en el detalle y enlazarlo.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:666`
- **Código Web:** `webapp/src/client/app/FilaRegistro.tsx:230`

### El detalle abierto en la web puede quedarse viejo, y no avisa si falla (REG-47, baja)

- **En el iPhone:** El detalle siempre enseña lo guardado en el teléfono.
- **En la web:** Si el registro cambia en el iPhone, el detalle ya pedido sigue con los datos de antes hasta recargar la página (al editarlo en la web sí se vuelve a pedir); si la petición falla, faltan filas y no se dice.
- **Ejemplo, y prueba de cierre:** Abrir un registro en la web, cambiar su tipo de cambio en el iPhone y volver: la fila se actualiza, pero el detalle sigue con el tipo de cambio de antes.
- **Arreglo:** Volver a pedir el detalle al refrescar la lista y ofrecer «Reintentar» si falla.
- **Nota:** Señalado el 17-dic y todavía abierto.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:935`
- **Código Web:** `webapp/src/client/app/Registros.tsx:127`, `webapp/src/client/app/Registros.tsx:139`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-849)

- **REG-15.** La hoja de editar cambia las etiquetas, la necesidad y «Mi parte» (las cuatro formas de repartir de la app).
- **REG-17.** Un gasto de grupo se clasifica: categoría y etiquetas y, si lo pagaste tú, la cuenta en la misma moneda. Un préstamo, un
  pago de grupo o una línea se cambian en el grupo.
- **REG-16.** De una transferencia cambian el monto, las dos cuentas, la fecha, la nota y las etiquetas, en las dos patas a la vez y también
  entre monedas distintas.
- **REG-18.** De un ajuste de saldo cambian la nota, la fecha y el monto. El monto del saldo inicial de una tarjeta y el de una parte en
  cuotas se cambian desde su cuenta: llevan apuntes que se rehacen con él.
- **REG-45.** El detalle dice el grupo por su nombre, con enlace.
- **REG-47.** El detalle se vuelve a pedir al refrescar la lista y, si falla, ofrece «Reintentar».
- **De paso:** «Editar registro» no cargaba las categorías y la suya salía vacía («Categoría» en vez de «Taxi»).
- REG-16 y REG-17 necesitan `webapp/supabase/web9_09_paridad_registros.sql`. Sin ella, de una transferencia siguen cambiando la nota y la
  fecha.
- Pruebas: `webapp/test/paridad2-registros/editar.test.ts` y `sql/correr.sh`.
