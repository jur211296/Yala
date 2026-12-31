---
id: 2026-12-29-paridad-pagos-detectar-y-calendario-2
status: done
priority: medium
area: "web, app, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Services/ScheduledPaymentPaidStatusHelper.swift
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/PagosCalendario.tsx
  - webapp/src/worker/lecturas/pagos.ts
  - webapp/src/worker/paid.ts
---
# Paridad app y web: Pagos: detectar repetidos y ver el calendario (2 de 2)

**Qué gana la persona.** Propone los pagos que se repiten, avisa si subieron y enseña cada día.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-detectar-y-calendario-2`: ahí está cada diferencia con su captura.

## Arreglos

### La web no avisa si un pago subió de precio o dejó de cobrarse (PAGO-34, media)

- **En el iPhone:** Tarjetas para actualizar el monto, dejarlo, pausar o decir que sigue activo.
- **En la web:** No existe.
- **Ejemplo, y prueba de cierre:** Netflix pasó de S/ 34.90 a S/ 44.90: la app ofrece actualizarlo.
- **Arreglo:** Misma detección en el servidor.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsView.swift:48`, `Yala/App/Views/Planning/PagosRecurrentes/RecurringChangesCards.swift:90-183`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:383-457`

### La línea de tiempo no está en la web (PAGO-37, media)

- **En el iPhone:** Tres vistas: Lista, Línea de tiempo y Calendario.
- **En la web:** Lista y calendario a la vez; sin línea de tiempo.
- **Arreglo:** Decidir si la lista por fecha de la web basta o se añade.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:264-307`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:376-474`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:427-453`

### Elegir un mes lejano cuesta más en la web (PAGO-38, baja)

- **En el iPhone:** Tocar el mes abre un selector.
- **En la web:** Solo flechas de mes en mes y «Este mes».
- **Ejemplo, y prueba de cierre:** Ir de diciembre a junio: seis clics.
- **Arreglo:** Selector de mes al tocar el rótulo.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:128-170`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:389-411`

### El calendario de la web no enseña los logos en cada día ni el total del día (PAGO-39, baja)

- **En el iPhone:** Cada día lleva los logos de sus pagos («+2» si hay más) y al tocarlo sale el total.
- **En la web:** Una marca de color por día y la lista al tocarlo, sin total.
- **Ejemplo, y prueba de cierre:** Día 5 con dos pagos de S/ 100 y S/ 45: la app dice S/ 145.
- **Arreglo:** Añadir el total del día y, con logos, el mosaico.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:596-764`, `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:805-811`
- **Código Web:** `webapp/src/client/app/PagosCalendario.tsx:68-93`, `webapp/src/client/app/Pagos.tsx:319-331`

### Pausados y terminados se muestran distinto (PAGO-41, baja)

- **En el iPhone:** Los pausados salen en el mes en que caen, con su fecha y cuántos son. Los terminados dejan de verse.
- **En la web:** Todos los pausados y terminados, en cualquier mes y sin fecha.
- **Ejemplo, y prueba de cierre:** Un seguro anual de junio en pausa: en la web sale en diciembre; en la app, solo en junio.
- **Arreglo:** Elegir una regla; añadir al menos la fecha en la web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift:311-349`, `Yala/App/Logic/ScheduledPaymentListLogic.swift:48-93`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:226-236`, `webapp/src/client/app/Pagos.tsx:350-363`

### Un pago cuyo registro borraste sale sin pagar en la web y pagado en la app (PAGO-47, baja)

- **En el iPhone:** Cuenta como pagado si tiene un registro enlazado o un borrador suyo ya aprobado.
- **En la web:** Solo cuenta los registros enlazados.
- **Ejemplo, y prueba de cierre:** Apruebas el borrador del pago en la Bandeja y luego borras su registro. App: la fecha sigue como pagada. Web: vuelve a «Por pagar».
- **Arreglo:** Usar la misma regla en los dos.
- **Nota:** Diferencia aceptada por escrito en el propio código de la web; el servidor no puede leer ese dato del borrador.
- **Código iPhone:** `Yala/App/Services/ScheduledPaymentPaidStatusHelper.swift:54-95`
- **Código Web:** `webapp/src/worker/paid.ts:10-15`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-873)

- **PAGO-34:** aviso de precio nuevo («Netflix subió a S/ 44.90», con «Actualizar» y «Dejar así») y de pago que dejó de cobrarse («Pausar el pago» y «Sigue activo»).
- **PAGO-37:** no se añade la línea de tiempo: la lista por fecha de la web ya dice lo mismo (D6 del encargo).
- **PAGO-38:** el rótulo del mes abre un selector con año y meses.
- **PAGO-39:** el día elegido enseña su total (día 5: S/ 145.00). El mosaico de logos ya estaba.
- **PAGO-41:** la web sigue la regla del iPhone. Un pago en pausa sale solo en el mes en que cae, con su fecha y cuántos hay; uno terminado no sale (D7). El seguro anual de junio sale solo en junio.
- **PAGO-47:** pagado es tener un registro enlazado, en los dos. En el iPhone, borrar el registro de un pago aprobado lo devuelve a pendiente (D8).
