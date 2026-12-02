---
id: 2026-12-02-auditoria-solo-gastos-2-4
status: backlog
priority: medium
area: solo-gastos
created: 2026-12-02
updated: 2026-12-02
source: encargo 2026-12-02-auditoria-solo-gastos-2-4
---

# Auditoría 2.4 del modo «Solo gastos» en todas las vistas y flujos

## Qué es

Informe, sin cambios en la app. Recorre con «Solo gastos» activo todas las pestañas y los flujos de entrada, y mide
contra la promesa de Ajustes («Oculta ingresos, transferencias y saldos en toda la app»). Parte de la auditoría de 2.2
(PR #641).

- Informe y causas con fichero y línea: `docs/analisis/auditoria-solo-gastos-2-4/informe.md`
- Capturas: `docs/analisis/auditoria-solo-gastos-2-4/capturas/` (31)
- Artifact con galería y selector por lote: https://claude.ai/artifact/8vER2ZoVYuDNU8rhESQ9Pe

## Resultado

18 hallazgos: 5 rompen, 7 confunden, 6 cosméticos.

- **Hero de Estadísticas**: vacío solo sin gastos en el período (corrección de Jürgen, 08:55), en las cuatro vistas.
  Causa en `StatsHeroView.swift:155-211`. Propuesta: «Sin gastos aún» en curso, «Sin gastos en este período» cerrado.
- **Editar cuenta**: en el modo cae al editor viejo de saldo, y el ajuste no cambia nada visible. Propuesta: «Gastado
  hasta hoy» de solo lectura y «Agregar un gasto que faltó».
- **Rompen además**: Sankey con ingresos, «Tus ingresos cubren el 2409 %», Nueva cuenta pide saldo, widget «Saldo».

## Lotes (una card cada uno en 2.4, sin implementar)

- A · Cuentas sin saldos (R3, R4, K3, C4)
- B · Estadísticas sin ingresos (R1, R2, C5, C2)
- C · Estadísticas sin gastos (C1, K6, Panel)
- D · Fuera de la pantalla (R5, C6, C7, K5)
- E · Pulido (K1, K2, C3, K4)

Espera la elección de Jürgen en el artifact.
