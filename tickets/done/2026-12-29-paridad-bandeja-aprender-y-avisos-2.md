---
id: 2026-12-29-paridad-bandeja-aprender-y-avisos-2
status: done
priority: low
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/client/i18n/areas/bandeja.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
---
# Paridad app y web: Bandeja: aprende y avisa (2 de 2)

**Qué gana la persona.** Aprende de cada comercio, enseña lo que viene y explica lo que sugirió la IA.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-aprender-y-avisos-2`: ahí está cada diferencia con su captura.

## Arreglos

### La web no marca lo que sugirió Yala IA en un pendiente (BAN-21, baja)

- **En el iPhone:** Marca «Sugerido por Yala IA» en la fila mientras sigue puesto lo que propuso.
- **En la web:** No la enseña (la marca se guarda solo en el iPhone).
- **Arreglo:** En la web: enseñar la marca en la fila y en el detalle.
- **Nota:** La IA de la Bandeja depende de un interruptor remoto.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftRowView.swift:246`, `Yala/App/Views/Inbox/InboxView.swift:891`
- **Código Web:** `(sin equivalente) webapp/src/client/app/BandejaDetalle.tsx:247`

### La web no ofrece guardar los 4 últimos dígitos en la cuenta (BAN-22, baja)

- **En el iPhone:** Si el correo trae «*1234», ofrece guardarlos en la cuenta para reconocerla la próxima vez.
- **En la web:** No lo ofrece.
- **Arreglo:** En la web: la misma oferta tras elegir cuenta.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:745`
- **Código Web:** `(sin equivalente) webapp/src/client/app/BandejaDetalle.tsx:348`

### La web exige una fecha cuando falta y pone límites distintos (BAN-26, baja)

- **En el iPhone:** Si no trae fecha usa la de llegada y no la cuenta como algo que falta. Deja elegir cualquier día pasado.
- **En la web:** La cuenta como «Fecha» que falta y no lo guarda en lote. No admite fechas de hace más de 10 años.
- **Arreglo:** Elegir una sola regla para los dos lados.
- **Nota:** Ninguno de los dos deja guardar una fecha futura.
- **Código iPhone:** `Yala/App/ViewModels/InboxViewModel.swift:431`, `Yala/App/Views/Transactions/Components/DatePickerSheet.swift:31`
- **Código Web:** `webapp/src/worker/lecturas/bandeja.ts:254`, `webapp/src/client/app/bandejaMotor.ts:102`, `webapp/src/worker/escrituraBandeja.ts:132`

### Las filas y los chips enseñan datos distintos (BAN-27, baja)

- **En el iPhone:** «Archivados» lleva su número; la lista va por días con su cabecera; la fila enseña cuenta, categoría y etiquetas; un pago de grupo se nombra («Pago a Ana»).
- **En la web:** «Archivados» sin número; la fecha va en cada fila, sin cabeceras; no salen cuenta ni etiquetas; un pago de grupo sin nota sale como «Sin descripción».
- **Arreglo:** En la web: número en Archivados, cuenta en la fila y nombre de los pagos de grupo.
- **Código iPhone:** `Yala/App/ViewModels/InboxViewModel.swift:431`, `Yala/App/Views/Inbox/InboxDraftRowView.swift:138`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:227`, `webapp/src/client/i18n/areas/bandeja.ts:70`

### Lo que corriges antes de descartar se pierde en la web (BAN-30, baja)

- **En el iPhone:** Guarda lo corregido y luego descarta; al recuperarlo, sigue ahí. Si cierras con cambios, avisa.
- **En la web:** Descarta con los datos originales. Si cambias de pendiente sin guardar, conserva la edición en la pestaña, sin aviso.
- **Arreglo:** En la web: guardar los cambios antes de descartar.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1999`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:389`, `webapp/src/client/app/BandejaDetalle.tsx:494`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-877)

- **BAN-21:** la app sube la marca de los últimos 50 pendientes en una preferencia sincronizada (sin SQL ni campo nuevo en iCloud) y la web enseña «Sugerido por Yala IA» en la fila y en el detalle mientras siga puesto lo propuesto. También la ven los otros iPhone de la persona.
- **BAN-22:** ofrece guardar los 4 últimos dígitos del aviso del banco en la cuenta elegida.
- **BAN-26:** una sola regla de fecha, la del iPhone: sin fecha vale el día de llegada y nunca futuro.
- **BAN-27:** número en Archivados, cuenta y etiquetas en la fila, cabeceras por día y «Pago a Ana».
- **BAN-30:** lo corregido se guarda antes de descartar.

Pruebas: `webapp/test/paridad3-bandeja/`. Capturas: `capturas/2026-12-30-paridad3-bandeja/`.
