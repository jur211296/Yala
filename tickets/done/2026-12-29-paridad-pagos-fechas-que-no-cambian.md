---
id: 2026-12-29-paridad-pagos-fechas-que-no-cambian
status: done
priority: high
area: "web, app, scheduled-payments"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/Utils/ScheduledPaymentDateCalculator.swift
  - shared-core/src/logic/schedule.ts
  - shared-core/src/toolCore.ts
  - webapp/src/client/app/PagoDetalle.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/lecturas/pagos.ts
  - webapp/src/worker/paid.ts
---
# Paridad app y web: Pagos: editar no cambia el día en que se repite

**Qué gana la persona.** Un pago del 31 o de lunes y jueves conserva sus días al editarlo en la web, y uno nuevo no sale vencido hoy.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-pagos-fechas-que-no-cambian`: ahí está cada diferencia con su captura.

## Arreglos

### Editar un pago en la web puede cambiarle para siempre el día en que se repite (PAGO-03, alta)

- **En el iPhone:** Al editar se conservan el día del mes y los días de la semana elegidos.
- **En la web:** Al cambiar la fecha de fin, cada cuánto o la frecuencia, el día se vuelve a sacar de la próxima fecha.
- **Ejemplo, y prueba de cierre:** Pago del día 31 con próxima fecha 28-feb-2027: le pones «Hasta» en la web y guardas. App: marzo sale el 31. Web: desde ahí sale siempre el 28. Un pago de lunes y jueves se queda solo con un día; uno del 29 de febrero pasa al 28.
- **Arreglo:** En la web, conservar día del mes, días de la semana y fecha anual guardados si la fecha no cambió; y ofrecerlos en el formulario.
- **Código iPhone:** `Yala/App/ViewModels/ScheduledPaymentEditorViewModel.swift:197-202`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:546-567`, `webapp/src/client/app/PagoDetalle.tsx:340-345`

### Un pago que empieza más adelante, el mismo día del mes que hoy, sale en la web como «Vence hoy» (PAGO-01, media)

- **En el iPhone:** El pago no aparece hasta su primera fecha.
- **En la web:** Aparece hoy como «Vence hoy» y suma en «Por pagar».
- **Ejemplo, y prueba de cierre:** Hoy 29-dic creas un pago mensual de S/ 500 con primer pago el 29-ene (día 29). App: diciembre sin ese pago. Web: 29-dic «Vence hoy» y S/ 500 más en «Por pagar · diciembre». Medido ejecutando el cálculo de la web: devuelve 2026-12-29.
- **Arreglo:** En el núcleo común: la fecha de hoy anterior al inicio solo sale si ya tiene un registro enlazado, como en la app.
- **Nota:** El arreglo en la app fue YAL-401 y no se llevó al núcleo común; también afecta a quien lo use en el servidor (Panel, conector de IA).
- **Código iPhone:** `Yala/Utils/ScheduledPaymentDateCalculator.swift:285-295`
- **Código Web:** `shared-core/src/logic/schedule.ts:164-170`

### Un pago cada dos semanas con domingo sale en fechas distintas (PAGO-08, media)

- **En el iPhone:** Cuenta las semanas según el país del teléfono: en Perú empiezan en domingo.
- **En la web:** Cuenta las semanas según el ajuste de Yala: si no lo cambiaste, empiezan en lunes.
- **Ejemplo, y prueba de cierre:** Cada 2 semanas, domingo y miércoles, próximo pago el miércoles 30-dic-2026. App (Perú): 10, 13, 24 y 27 de enero. Web: 3, 13, 17, 27 y 31 de enero. Un pago más en el mes.
- **Arreglo:** Usar el mismo primer día de semana en los dos: la preferencia de Yala también en los pagos de la app.
- **Nota:** Solo pagos de varios días a la semana con intervalo de 2 o más y domingo incluido. El cálculo se ejecutó con las dos semanas; que un teléfono en Perú empieza en domingo sale de los datos regionales estándar.
- **Código iPhone:** `Yala/Utils/ScheduledPaymentDateCalculator.swift:172-201`, `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:541`
- **Código Web:** `shared-core/src/logic/schedule.ts:103-117`, `shared-core/src/toolCore.ts:205-209`

### No se pueden elegir varios días de la semana en la web (PAGO-17, media)

- **En el iPhone:** Un pago semanal admite varios días (lunes y jueves).
- **En la web:** Solo el día de la primera fecha.
- **Ejemplo, y prueba de cierre:** Clases lunes y jueves: en la web hacen falta dos pagos.
- **Arreglo:** Selector de días cuando la frecuencia es semanal.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1156-1218`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:563`, `webapp/src/client/app/PagoDetalle.tsx:499-515`

### El día del mes y la fecha anual no se eligen aparte en la web (PAGO-18, media)

- **En el iPhone:** «Día del mes» (1 a 31) y «Fecha anual» se eligen aparte de la fecha de inicio.
- **En la web:** Salen siempre de la primera fecha.
- **Ejemplo, y prueba de cierre:** Un pago que cae el 31 y empieza en febrero: en la app eliges 31; en la web solo puedes elegir el 28.
- **Arreglo:** Añadir ambos selectores a la web.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1220-1275`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:562-565`

### Reanudar un pago desde la web no lo lleva a la próxima fecha (PAGO-31, media)

- **En el iPhone:** «Reanudar» mueve la próxima fecha a la primera desde hoy.
- **En la web:** Encender «Activo» deja la fecha vieja.
- **Ejemplo, y prueba de cierre:** Pago pausado con próxima fecha en septiembre y reanudado el 29-dic: con «Reanudar» en la app la próxima fecha pasa a la siguiente desde hoy; al activarlo en la web sigue en septiembre.
- **Arreglo:** Al activar desde la web, mover la próxima fecha como hace «Reanudar».
- **Nota:** El interruptor «Activo» del editor de la app tampoco mueve la fecha; solo el botón «Reanudar».
- **Código iPhone:** `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:337-366`, `Yala/App/Logic/ScheduledPaymentListLogic.swift:149-166`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:543`

### La web deja crear un pago con la primera fecha en el pasado (PAGO-29, baja)

- **En el iPhone:** La primera fecha es hoy o después.
- **En la web:** Sin mínimo.
- **Ejemplo, y prueba de cierre:** Primera fecha 1-dic creada el 29-dic: la web lo guarda; en diciembre no sale porque es anterior a su creación.
- **Arreglo:** Poner hoy como mínimo al crear.
- **Código iPhone:** `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1110`, `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift:1311`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:513-515`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-823)

- **PAGO-03.** Al cambiar la fecha de fin, cada cuánto o la frecuencia, la web conserva los días guardados: el pago del 31 sale el 31 en marzo, el de lunes y jueves conserva los dos y el del 29 de febrero sigue en el 29.
- **PAGO-01.** El núcleo común pregunta como la app: la fecha de hoy anterior al inicio solo sale si ya tiene un registro enlazado. El pago del 29 de enero no sale el 29 de diciembre.
- **PAGO-08.** La app cuenta las semanas con el ajuste de Yala, también al avanzar un pago y al reconocer un pendiente atrasado. Los dos dan 3, 13, 17, 27 y 31 de enero con la semana en lunes.
- **PAGO-17 y PAGO-18.** El formulario web tiene días de la semana, día del mes (1 a 31) y fecha anual. El primer pago es la primera fecha de esa regla desde la de inicio.
- **PAGO-31.** Activar un pago pausado lo lleva a su próxima fecha desde hoy. Una fecha elegida a mano en el mismo guardado manda.
- **PAGO-29.** Uno nuevo empieza hoy o después, en el formulario y en el servidor.

Pruebas con los mismos ejemplos: `YalaTests/ParidadPagos/` y `webapp/test/paridad-pagos/fechas.test.ts`. Queda un caso raro al cambiar el primer día de la semana: `2026-12-29-pendiente-atrasado-al-cambiar-la-semana`.
