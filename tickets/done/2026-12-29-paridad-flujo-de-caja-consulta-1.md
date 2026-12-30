---
id: 2026-12-29-paridad-flujo-de-caja-consulta-1
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/FlujoDeCaja.tsx
  - webapp/src/worker/lecturas/flujo.ts
---
# Paridad app y web: Flujo de caja: verlo completo (1 de 2)

**Qué gana la persona.** Ya se puede consultar en la web; falta abrir cada línea, sus pagos y las gráficas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-flujo-de-caja-consulta-1`: ahí está cada diferencia con su captura.

**La lectura ya está en `2.4`** (PR 1764), pero necesita `webapp/supabase/web8_04_flujo_lectura.sql` aplicado y un despliegue para verse.

## Arreglos

### No se ven ni se eligen los pagos de una línea (EST-61, media)

- **En el iPhone:** Una línea puede ser la suma de varios pagos planificados, con un monto extra; se añaden, se quitan y se mueven entre líneas.
- **En la web:** El importe ya los tiene en cuenta, pero no dice cuáles son.
- **Arreglo:** Enseñar los pagos al abrir una línea.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift:178`, `Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoElegirPagosSheet.swift:69-91`, `Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoPagosDeLineaCard.swift:33`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:278-325`

### No se puede abrir una categoría para ver su detalle y sus registros (EST-62, media)

- **En el iPhone:** Tocar una línea abre cuánto llevas, cuánto te queda, cómo se calcula el límite, los últimos seis meses y los registros del mes, con «Ver en Registros».
- **En la web:** Las filas de «Real y estimado» no se tocan.
- **Arreglo:** Como mínimo, enlazar cada fila con sus registros del mes.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:406`, `Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift:521-542`, `Yala/App/Views/Reports/CashFlow/DetalleLinea/FlujoDetalleLineaSeisMesesView.swift:40`, `Yala/App/Views/Reports/CashFlow/DetalleLinea/FlujoDetalleLineaRegistrosView.swift:95`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:293-314`

### Los ingresos salen en una sola cifra (EST-63, media)

- **En el iPhone:** «Ingresos» se abre en sus líneas, con lo esperado, lo recibido y lo que falta recibir.
- **En la web:** Solo el total de ingresos: en el mes y en la tabla. Las líneas de ingreso no se ven, aunque el servidor las manda.
- **Ejemplo, y prueba de cierre:** Sueldo 3,000 recibido y Freelance 800 pendiente: la web dice «Entró 3,000» y «Falta entrar 800», sin decir de qué.
- **Arreglo:** Pintar también las filas de ingresos.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:242-264`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:50-68`, `webapp/src/client/app/FlujoDeCaja.tsx:359`, `webapp/src/worker/lecturas/flujo.ts:560`

### Los gastos se ven por categoría, no por línea (EST-64, media)

- **En el iPhone:** Cada categoría se abre en sus líneas (subcategorías), y lo que no tiene subcategoría sale aparte.
- **En la web:** Una fila por categoría.
- **Ejemplo, y prueba de cierre:** Hogar con Alquiler 1,500 y Luz 120: la web solo dice Hogar 1,620.
- **Arreglo:** Mandar las líneas de cada categoría y poder abrirla.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:360-385`, `Yala/App/Views/Reports/CashFlow/DetalleMes/FlujoDetalleMesGrupoView.swift:34`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:280`, `webapp/src/worker/lecturas/flujo.ts:561`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-862). Pruebas en `webapp/test/paridad2-flujo-consulta/`. Solo consulta: elegir pagos y cambiar límites son de `2026-12-29-paridad-flujo-de-caja-editar-*`.

- **EST-61** El detalle de una línea enseña «Pagos de esta línea»: cada pago con su frecuencia, su próxima fecha y lo que suma ese mes, por qué alguno no suma (pausado, terminado, no cae, ya no está) y el extra. La fila dice «4 pagos + extra».
- **EST-62** Tocar una línea abre su detalle: cuánto llevas, cuánto te queda, cómo se calcula el límite, los últimos seis meses y los registros del mes, con «Ver en Registros».
- **EST-63** «Ingresos» sale en sus líneas: Sueldo 3,000 y Freelance «Falta recibir 800». También en la tabla mes a mes.
- **EST-64** Cada categoría se abre en sus líneas: Hogar 1,620 con Alquiler 1,500 y Luz 120. Lo anotado sin subcategoría sale aparte.
