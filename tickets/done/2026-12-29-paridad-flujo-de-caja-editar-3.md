---
id: 2026-12-29-paridad-flujo-de-caja-editar-3
status: done
priority: high
area: "web, app, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/Services/CloudSync/EntityEmissionMap.swift
  - webapp/src/client/app/FlujoDeCaja.tsx
  - webapp/src/worker/lecturas/flujo.ts
---
# Paridad app y web: Flujo de caja: crear y cambiar tu plan (3 de 3)

**Qué gana la persona.** El plan se crea, se ajusta y se reinicia en la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-flujo-de-caja-editar-3`: ahí está cada diferencia con su captura.

**La lectura ya está en `2.4`** (PR 1764), pero necesita `webapp/supabase/web8_04_flujo_lectura.sql` aplicado y un despliegue para verse.

## Arreglos

### Los préstamos con personas no entran en el flujo (EST-68, alta)

- **En el iPhone:** La devolución de un préstamo con fecha acordada suma o resta en su mes; sin fecha, sale aparte.
- **En la web:** No se cuentan, y la página lo dice al pie.
- **Ejemplo, y prueba de cierre:** Ana te devuelve S/ 500 el 15 de enero: el cierre de enero sale S/ 500 más alto en la app.
- **Arreglo:** Mismo arreglo de fondo que los préstamos en Estadísticas: subir la marca a la nube.
- **Nota:** Depende del SQL de préstamos. El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:254`, `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:281`, `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:298`, `Yala/App/Logic/Prestamos/PrestamosEnFlujo.swift:89`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:484`, `webapp/src/worker/lecturas/flujo.ts:14`

### «Gastos no considerados» no se abre ni se decide qué contar a futuro (EST-65, media)

- **En el iPhone:** Se abre en sus categorías; cada una se agrega al plan con «+» y los gastos fijos tienen «Considerar a futuro». También hay «Ingresos no considerados».
- **En la web:** Sale como una fila sin detalle. Respeta lo que apagaste en el iPhone, pero no deja cambiarlo.
- **Arreglo:** Abrir la fila con lo que ya manda el servidor («dentro») y, con permiso de escritura, sus dos acciones.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:253-262`, `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:282-290`, `Yala/App/Views/Reports/CashFlow/CashFlowOthersSheet.swift:279`, `Yala/App/Views/Reports/CashFlow/CashFlowOthersSheet.swift:286`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:50-53`, `webapp/src/worker/lecturas/flujo.ts:171`

### No se elige cuántos meses ver ni se reinicia el plan (EST-66, media)

- **En el iPhone:** «Cuántos meses ver» (de 1 a 24 adelante y de 0 a 12 atrás) y «Reiniciar plan», en el menú.
- **En la web:** Usa los meses guardados en el plan y no los cambia.
- **Arreglo:** Con escritura, añadir las dos opciones.
- **Nota:** El interruptor «Mostrar acumulado» de esa hoja se guarda pero ninguna pantalla de la app lo usa (grep showAccumulatedBalance). El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/FinancialReportView.swift:436-450`, `Yala/App/Views/Reports/CashFlow/CashFlowHorizonSheet.swift:25`, `Yala/App/Views/Reports/CashFlow/CashFlowHorizonSheet.swift:38`
- **Código Web:** `webapp/src/worker/lecturas/flujo.ts:378-380`

### No salen el aporte a tus metas ni el pago de la tarjeta (EST-69, media)

- **En el iPhone:** Bajo los gastos dice cuánto va a tus metas, cuánto te quedaría después y qué meta se cumple ese mes. También el pago de cada tarjeta, con la nota de que ya está contado.
- **En la web:** No aparecen.
- **Ejemplo, y prueba de cierre:** Te quedan S/ 800 y aportas 300 a «Viaje»: la app dice que después te quedarían 500.
- **Arreglo:** Añadir las dos filas; las metas ya se leen en la web.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:65`, `Yala/App/Views/Reports/CashFlow/Metas24/FlujoParaMetasSeccion.swift:13-60`, `Yala/App/Views/Reports/CashFlow/CashFlowCardPaymentRow.swift:1`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:453-468`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-863)

- **EST-68.** La devolución de un préstamo con fecha suma o resta en su mes; sin fecha sale en gris y no cuenta. Ana te devuelve S/ 500 el 15 de enero: enero cierra S/ 500 más alto. Los trece casos de `PrestamosFlujoSaldoTests` dan el mismo cierre. La marca la sube el iPhone con YAL-857, así que `EntityEmissionMap.swift` no cambió.
- **EST-65.** «Gastos no considerados» e «Ingresos no considerados» se abren por categoría y subcategoría, con «+» y, en los meses que vienen, «Considerar a futuro».
- **EST-66.** «Cuántos meses ver» (de 1 a 24 adelante, de 0 a 12 atrás) y «Reiniciar plan». «Mostrar acumulado» no se puso: ninguna pantalla lo usa.
- **EST-69.** «Para metas», con lo que quedaría después y la meta que se cumple ese mes, y el pago de cada tarjeta. Te quedan 800 y aportas 300: después te quedarían 500.

Pruebas: `webapp/test/paridad2-flujo-editar/extras.test.ts` y `plan.test.ts`.

Para verse necesita `webapp/supabase/web9_19_paridad_flujo.sql` aplicada y un despliegue de la web. Capturas: `capturas/2026-12-30-paridad2-flujo-editar/`.
