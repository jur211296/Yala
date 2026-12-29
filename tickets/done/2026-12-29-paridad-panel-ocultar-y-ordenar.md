---
id: 2026-12-29-paridad-panel-ocultar-y-ordenar
status: done
priority: high
area: "web, panel"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/panel/Tarjetas.tsx
  - webapp/src/client/app/preferencias.ts
  - webapp/src/worker/lecturas/preferencias.ts
  - webapp/supabase/ (migración nueva)
  - webapp/test/paridad/preferencias-panel.test.ts
  - webapp/test/preferencias.test.ts
---
# Paridad app y web: Panel: ocultar y ordenar vale en los dos lados

**Qué gana la persona.** Lo que ocultas u ordenas en el iPhone se ve igual en la web, y guardar en la web no borra lo del iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-panel-ocultar-y-ordenar`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### Ocultar u ordenar Presupuestos y Pagos planificados no pasa entre el iPhone y la web, y guardar en la web borra lo del iPhone (PANEL-01, alta)

- **En el iPhone:** Lo que ocultas u ordenas en el engranaje de Planificación se respeta y se guarda en tu cuenta.
- **En la web:** Ignora lo que ocultaste en el iPhone y sigue enseñando las dos tarjetas. Al guardar «Configurar Panel» escribe unos nombres que el iPhone no reconoce: allí no se oculta nada y se pierde lo que tenías puesto.
- **Ejemplo, y prueba de cierre:** En el iPhone ocultas Presupuestos: la web lo sigue enseñando. Luego en la web ocultas Pagos planificados y guardas: en la web desaparece, en el iPhone sigue, y Presupuestos vuelve a salir en el iPhone.
- **Arreglo:** Web: leer y escribir los nombres del iPhone (presupuestos, pagos_planificados) en el cliente, el servidor y la función de la base; aceptar los viejos al leer.
- **Nota:** Requiere aplicar SQL. Las pruebas de la web usan los nombres equivocados, por eso no lo detectan.
- **Código iPhone:** `Yala/App/Models/WidgetModels.swift:20`, `Yala/App/Models/WidgetModels.swift:21`, `Yala/App/ViewModels/PanelViewModel.swift:1170`, `Yala/App/ViewModels/PanelViewModel.swift:1188`
- **Código Web:** `webapp/src/client/app/preferencias.ts:292`, `webapp/src/worker/lecturas/preferencias.ts:251`, `webapp/supabase/web7_03_preferencias_escritura.sql:83`

### La web no respeta qué tarjetas de Tendencias ocultaste ni su orden (PANEL-15, media)

- **En el iPhone:** De fábrica solo se ve la gráfica de Tendencias; promedio diario y entradas y salidas se encienden en el engranaje.
- **En la web:** Siempre enseña el gasto del período, el saldo, entradas y salidas y el día de la semana.
- **Ejemplo, y prueba de cierre:** Sin tocar nada, el iPhone enseña una tarjeta en Tendencias; la web, cuatro.
- **Arreglo:** Web: leer lo oculto y el orden de Tendencias y aplicarlo a sus tarjetas.
- **Código iPhone:** `Yala/App/Models/PanelDefaults.swift:51`, `Yala/App/Models/PanelDefaults.swift:56`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:313`, `webapp/src/client/app/panel/Tarjetas.tsx:378`

### «Tipo de cambio» sale aunque lo tengas oculto y no se puede quitar en la web (PANEL-17, media)

- **En el iPhone:** Está en Herramientas, que viene oculta; se enciende en «Configurar Panel».
- **En la web:** Sale siempre que uses más de una moneda, dentro de Tendencias. «Configurar Panel» no la ofrece.
- **Ejemplo, y prueba de cierre:** Cuenta en soles y en dólares, sin tocar nada: en el iPhone no hay tarjeta; en la web sí.
- **Arreglo:** Web: tratar Herramientas como una sección más, con su orden y su interruptor.
- **Nota:** Sin monedas secundarias, la app pide elegirlas y la web usa las de tus cuentas.
- **Código iPhone:** `Yala/App/Models/PanelDefaults.swift:95`, `Yala/App/Views/Panel/ExchangeRateWidget.swift:423`
- **Código Web:** `webapp/src/client/app/Panel.tsx:329`, `webapp/src/client/app/Panel.tsx:478`, `webapp/src/worker/lecturas/divisas.ts:92`

### Restablecer el orden no pide confirmación en la web (PANEL-46, baja)

- **En el iPhone:** Pregunta «¿Restablecer el orden original?» antes de hacerlo.
- **En la web:** Lo restablece al momento, aunque no se guarda hasta tocar «Guardar».
- **Arreglo:** Se puede dejar así: en la web hay «Cancelar».
- **Código iPhone:** `Yala/App/Views/Panel/PanelSectionsConfigView.swift:89`
- **Código Web:** `webapp/src/client/app/Panel.tsx:515`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-828)

- **PANEL-01.** La web lee y guarda los nombres del iPhone. Los viejos se entienden al leer y el siguiente guardado los corrige. Solo se guarda lo que cambió.
- **PANEL-15.** Tendencias respeta lo oculto y el orden. Sin tocar nada sale una tarjeta, con un selector Gastos | Saldo; las otras dos se encienden en «Configurar Panel».
- **PANEL-17.** «Tipo de cambio» es la sección Herramientas: apagada de fábrica, con interruptor y orden.
- **PANEL-46.** Sigue sin preguntar, como permite el ticket: nada se guarda hasta tocar «Guardar».

**SQL:** `webapp/supabase/web9_02_paridad_panel.sql`, antes de desplegar la web. Pruebas: `webapp/test/paridad-panel-ocultar/`.
