---
id: 2026-12-29-paridad-flujo-de-caja-editar-2
status: done
priority: high
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/FlujoDeCaja.tsx
  - webapp/src/worker/lecturas/flujo.ts
---
# Paridad app y web: Flujo de caja: crear y cambiar tu plan (2 de 3)

**Qué gana la persona.** El plan se crea, se ajusta y se reinicia en la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-flujo-de-caja-editar-2`: ahí está cada diferencia con su captura.

**La lectura ya está en `2.4`** (PR 1764), pero necesita `webapp/supabase/web8_04_flujo_lectura.sql` aplicado y un despliegue para verse.

## Arreglos

### No se pueden añadir, cambiar ni quitar líneas del plan (EST-60, alta)

- **En el iPhone:** «Agregar línea» desde tus gastos, desde un pago planificado o a mano. Cada línea cambia su límite, su forma de cálculo (promedio de 3, 6 o 12 meses, último mes, tendencia, monto fijo o pagos planificados), su moneda y su alcance: solo un mes, desde un mes o todos. También se elimina.
- **En la web:** Solo lectura.
- **Ejemplo, y prueba de cierre:** Subir el límite de Supermercado de S/ 600 a 700 desde enero: hay que ir al iPhone.
- **Arreglo:** Segundo lote del Flujo web: escritura de líneas y de ajustes por mes.
- **Nota:** Necesita SQL de escritura. El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowAddLineSheet.swift:62-107`, `Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift:278`, `Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift:344`, `Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift:542`, `Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift:428-476`, `Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift:950`, `Yala/App/Views/Reports/CashFlow/CashFlowDetailLineRow.swift:96-105`, `Yala/App/Views/Reports/CashFlow/CambiarLimite/FlujoCambiarLimiteLogica.swift:1`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:3`, `webapp/src/client/app/FlujoDeCaja.tsx:278-325`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-863)

«Agregar línea» desde tus gastos o ingresos, desde un pago planificado o a mano; «Cambiar» en el detalle abre «Cálculo del monto»; y «Eliminar línea». Se ofrecen las formas de calcular de la app: pagos planificados con extra, promedio de 6 y de 3 meses, último mes y monto fijo, también en otra moneda. Promedio de 12 meses y tendencia salen si la línea ya los tenía, como en el iPhone.

El ejemplo, fijado con una prueba: Supermercado de S/ 600 a 700 desde enero deja diciembre en 600 y de enero en adelante en 700.

- Servidor: `webapp/src/worker/escrituraFlujo.ts`. Pantalla: `CalculoLinea.tsx` y `AgregarLinea.tsx`, en `webapp/src/client/app/flujo/`.
- Pruebas: `webapp/test/paridad2-flujo-editar/plan.test.ts` y `sql/correr.sh`.

Para verse necesita `webapp/supabase/web9_19_paridad_flujo.sql` aplicada y un despliegue de la web. Capturas: `capturas/2026-12-30-paridad2-flujo-editar/`.
