---
id: 2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-3
status: backlog
priority: medium
area: "web, app, panel, statistics"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Panel/HeroMonthView.swift
  - Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift
  - Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift
  - Yala/App/Views/Reports/FinancialReportView.swift
  - Yala/App/Views/Reports/PivotRowView.swift
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/app/Panel.tsx
---
# Paridad app y web: ¿Lo llevamos al iPhone? Estadísticas, Panel y grupos (3 de 4)

**Qué gana la persona.** Hoy solo en la web: qué movió tu gasto, seis meses por fila, «Recordar» y anular invitaciones.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-estadisticas-panel-y-grupos-3`: ahí está cada diferencia con su captura.

## Cómo quedó (2026-12-31, YAL-891)

Hechas EST-58, PANEL-33 y PANEL-45. Quedan EST-57, EST-73 y PANEL-44, que son decisiones de producto y tienen propuesta en https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Capturas en `capturas/2026-12-31-paridad4-estadisticas-reportes/`.

## Arreglos

### Tocar una fila abre sus registros; plegar y abrir grupos (EST-57, media)

- **En el iPhone:** La tabla sale siempre abierta y las filas no se tocan.
- **En la web:** Cada grupo se pliega («Abrir todo» y «Plegar todo») y la última fila abre Registros con ese filtro.
- **Arreglo:** En la app: que la fila abra sus registros.
- **Código iPhone:** `Yala/App/Views/Reports/PivotRowView.swift:1`, `Yala/App/Views/Reports/FinancialReportView.swift:359`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:249-260`, `webapp/src/client/app/Reportes.tsx:550`, `webapp/src/client/app/Reportes.tsx:783`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Es todo toque: no se construye hasta que Jürgen elija entre las propuestas A, B y D. Recomendación para entonces: plegar los grupos y que la última fila abra sus registros.

### Exportar la Comparativa a CSV (EST-58, baja)

- **En el iPhone:** La Comparativa no se exporta ni se comparte.
- **En la web:** «Exportar a CSV» descarga la tabla.
- **Arreglo:** Añadir compartir en la barra de Reportes.
- **Código iPhone:** `Yala/App/Views/Reports/FinancialReportView.swift:436-450`, `grep export, ShareLink y CSV en Views/Reports: sin resultados`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:172`, `webapp/src/client/app/Reportes.tsx:730`
- **Hecho (31-dic-2026, YAL-891):** botón de compartir en la barra de la Comparativa. El archivo lleva las columnas, los signos y la fila final del de Yala web, con lo que enseña la tabla en ese momento.

### Tabla «Mes a mes» y el mes más ajustado (EST-73, baja)

- **En el iPhone:** Se mira un mes cada vez.
- **En la web:** Una tabla con todos los meses (ingresos, categorías, disponible y acumulado) y la Gota dice cuál es el mes más justo.
- **Arreglo:** Valorarlo para la app en iPad o ventana ancha.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift:43-57`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:328-378`, `webapp/src/client/app/FlujoDeCaja.tsx:46`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Recomendación: marcar el mes más justo en la tira de meses, sin la tabla.

### La web explica el saldo con tus propias cuentas (PANEL-33, baja)

- **En el iPhone:** Explica con un ejemplo y una lista de cuentas para elegir.
- **En la web:** Desglosa cuenta por cuenta cuánto aporta a tu saldo, cuáles no suman y por qué.
- **Ejemplo, y prueba de cierre:** La web enseña «BCP 1,200 · Visa −300 · Tu saldo hoy 900».
- **Arreglo:** App: llevar el desglose a la hoja del «?».
- **Nota:** La web no explica «Te queda», que la app sí incluye.
- **Código iPhone:** `Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift:54`, `Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift:132`, `Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift:55`
- **Código Web:** `webapp/src/client/app/Cuentas.tsx:159`, `webapp/src/client/app/Cuentas.tsx:143`
- **Hecho (31-dic-2026, YAL-891):** en la hoja del «?», tras el ejemplo: cuánto pone cada cuenta, el total del Panel, cuáles no cuentan en «Tu dinero hoy» y cuáles no suman, con su motivo. Con el Panel filtrado por cuentas, salen solo esas.

### La lista de pendientes y las entradas y salidas del mes solo están en el Panel de la web (PANEL-44, baja)

- **En el iPhone:** El Panel tiene el botón de la Bandeja con el número de pendientes, pero no los lista; bajo el saldo no hay entradas ni salidas.
- **En la web:** Enseña los primeros pendientes de la Bandeja y, bajo el saldo, «Entradas este mes» y «Salidas este mes».
- **Ejemplo, y prueba de cierre:** Con cinco pagos por confirmar, la app enseña un 5 sobre la bandeja y la web los primeros de la lista.
- **Arreglo:** Decidir si se llevan a la app. En la web, las entradas y salidas deberían seguir el período elegido.
- **Nota:** Con «Mes pasado», la web sigue enseñando las de este mes, y lo dice.
- **Código iPhone:** `Yala/App/Views/Panel/HeroMonthView.swift:287`
- **Código Web:** `webapp/src/client/app/Panel.tsx:308`, `webapp/src/client/app/Panel.tsx:249`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Recomendación: una tarjeta «Por revisar» con los tres primeros pendientes, solo si hay.

### Las flechas para ir al período anterior o siguiente solo están en la web (PANEL-45, baja)

- **En el iPhone:** En el Panel se elige el período en un menú; las flechas están en Estadísticas.
- **En la web:** Flechas a los lados del período, también en el Panel.
- **Ejemplo, y prueba de cierre:** Ir de diciembre a octubre: dos toques en la web; en el Panel de la app, un rango a mano.
- **Arreglo:** App: usar en el Panel el control con flechas de Estadísticas.
- **Código iPhone:** `Yala/App/Views/Panel/HeroMonthView.swift:85`, `Yala/App/Views/Statistics/Components/StatisticsPeriodControl.swift:74`
- **Código Web:** `webapp/src/worker/lecturas/periodos.ts:105`, `webapp/src/client/app/Panel.tsx:284`
- **Hecho (31-dic-2026, YAL-891):** el Panel lleva el control con flechas de Estadísticas, sin la línea de días debajo. De diciembre a octubre, dos toques.

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
