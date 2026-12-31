---
id: 2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-2
status: backlog
priority: medium
area: "app, statistics"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Reports/FinancialReportView.swift
  - Yala/App/Views/Statistics/InsightsTabView.swift
  - Yala/App/Views/Statistics/TrendsTabView.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Estadísticas, Panel y grupos (2 de 4)

**Qué gana la persona.** Hoy solo en la web: qué movió tu gasto, seis meses por fila, «Recordar» y anular invitaciones.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-estadisticas-panel-y-grupos-2`: ahí está cada diferencia con su captura.

## Cómo quedó (2026-12-31, YAL-891)

Nada implementado: EST-46, EST-47, EST-48 y EST-56 son decisiones de producto y tienen propuesta en https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Capturas en `capturas/2026-12-31-paridad4-estadisticas-reportes/`.

## Arreglos

### «Mes a mes» en números y «Necesidades por mes» (EST-46, baja)

- **En el iPhone:** Entradas y salidas solo en gráfica; la necesidad se ve en Distribución.
- **En la web:** Una lista con entradas, salidas y resultado de cada mes, y una gráfica con la necesidad de los últimos seis meses.
- **Arreglo:** Valorarlo para la app.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:1156`, `Yala/App/Views/Statistics/CategoriesTabView.swift:941`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:173`, `webapp/src/client/app/estadisticas/Tendencias.tsx:181`, `webapp/src/client/app/estadisticas/Tendencias.tsx:388`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Recomendación: una tarjeta «Mes a mes» en Tendencias, sin «Necesidades por mes».

### Ocho categorías y aviso de lo que no tiene categoría en Resumen (EST-47, baja)

- **En el iPhone:** Resumen nombra solo la categoría que más pesa.
- **En la web:** Enseña las 8 primeras con su cambio y avisa «N registros sin categoría».
- **Arreglo:** Ninguno urgente.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:625`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:219`, `webapp/src/client/app/Estadisticas.tsx:261-275`, `webapp/src/client/app/Estadisticas.tsx:286`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Recomendación: las tres primeras categorías con su cambio y el aviso de los registros sin categoría. Lo que pase al tocar queda aplazado hasta que elija entre las propuestas A, B y D.

### Avisar de lo que quedó fuera por falta de tipo de cambio (EST-48, baja)

- **En el iPhone:** La cifra sale sin avisar de cuántos registros quedaron sin convertir.
- **En la web:** Dice cuántos movimientos no se pudieron convertir.
- **Arreglo:** Valorarlo para la app.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:509`, `grep sinConvertir en Views/Statistics: sin equivalente`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:502`, `webapp/src/worker/lecturas/estadisticas.ts:390`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Medido: el iPhone no deja fuera lo que no reconoce, lo suma como dólares y pone «≈» (`normalizeCurrencyCode`). Recomendación: decirlo en el «?» solo cuando pase; sacarlo del total cambia cifras en toda la app.

### Qué movió tu gasto, cuatro cifras y seis meses de historia (EST-56, media)

- **En el iPhone:** Solo la tabla y «Te quedó».
- **En la web:** Arriba hay cuatro cifras (Ingresos, Gastos, Te quedó y «Guardaste de lo que entró»), «Qué movió tu gasto», «Lo que más cambió», la frase de la Gota y seis barras por fila.
- **Arreglo:** Valorar «Qué movió tu gasto» para la app.
- **Código iPhone:** `Yala/App/Views/Reports/FinancialReportView.swift:281`, `Yala/App/Views/Reports/FinancialReportView.swift:359`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:402-450`, `webapp/src/client/app/Reportes.tsx:472-537`, `webapp/src/client/app/Reportes.tsx:573`
- **Propuesta, espera a Jürgen (31-dic-2026, YAL-891):** https://claude.ai/artifact/NTsfp1ATa4JqdMo74ZQrK3. Recomendación: solo «Qué movió tu gasto», encima de la tabla. Lo que pase al tocar queda aplazado hasta que elija entre las propuestas A, B y D.

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
