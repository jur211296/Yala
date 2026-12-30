---
id: 2026-12-29-paridad-flujo-de-caja-editar-1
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
# Paridad app y web: Flujo de caja: crear y cambiar tu plan (1 de 3)

**Qué gana la persona.** El plan se crea, se ajusta y se reinicia en la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-flujo-de-caja-editar-1`: ahí está cada diferencia con su captura.

**La lectura ya está en `2.4`** (PR 1764), pero necesita `webapp/supabase/web8_04_flujo_lectura.sql` aplicado y un despliegue para verse.

## Arreglos

### No se puede crear el plan desde la web (EST-59, alta)

- **En el iPhone:** Un asistente propone tus ingresos y gastos de los últimos 6 meses, dice con cuánto empiezas y cuánto te queda al mes, y crea el plan.
- **En la web:** El Flujo de caja de la web es solo para consultar. Sin plan, la página dice que lo hagas en el iPhone.
- **Ejemplo, y prueba de cierre:** Quien usa solo la web nunca llega a ver su Flujo de caja.
- **Arreglo:** Portar el asistente (generateSuggestions y createPlan) y dar permiso de escritura en las tablas del plan.
- **Nota:** Necesita SQL de escritura. El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift:127`, `Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift:192`, `Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift:325`, `Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift:660`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:393`, `webapp/src/client/app/FlujoDeCaja.tsx:408-419`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-863)

El Flujo de caja sin plan abre el armado del iPhone: «Tienes hoy», tus ingresos y gastos de los últimos seis meses ya elegidos (se marcan, se quitan y se cambia cómo se calcula cada uno), cuánto te queda al mes y «Crear mi plan». Sin ingresos en los registros pregunta cuánto recibes. La propuesta es la de `generateSuggestions`, fijada con los datos y las cifras de `FlujoCrearPlanArmadoTests`.

- Servidor: `webapp/src/worker/lecturas/flujoPlan.ts` y `webapp/src/worker/escrituraFlujo.ts`. Pantalla: `webapp/src/client/app/flujo/CrearPlan.tsx`.
- Pruebas: `webapp/test/paridad2-flujo-editar/plan.test.ts`.

Para verse necesita `webapp/supabase/web9_19_paridad_flujo.sql` aplicada y un despliegue de la web. Capturas: `capturas/2026-12-30-paridad2-flujo-editar/`.
