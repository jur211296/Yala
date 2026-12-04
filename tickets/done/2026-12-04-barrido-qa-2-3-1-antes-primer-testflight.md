---
id: 2026-12-04-barrido-qa-2-3-1-antes-primer-testflight
status: done
priority: high
area: "qa"
created: 2026-12-04
updated: 2026-12-04
source: "encargo encargos/lanzados/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md · card tablero-barrido-qa-de-2-3-1-en-el-iphone-14-ante-9h0p"
---

# Barrido de QA de 2.3.1 en el iPhone 14 antes del primer TestFlight

Hecho el 4-dic-2026 en la Mini, con el iPhone 14 por Device MCP y Yala Dev de `origin/2.3.1` (`a6e84f422`) contra
staging.

## Resultado

- Lo nuevo de 2.3.1 pasa en el iPhone 14: primer uso (L07), hoja «Cuenta» sin cuentas, el «+» único, Solo gastos lote D,
  Compartido con la categoría elegida, Dividir una boleta sin coma y la sugerencia en vivo de la Bandeja.
- Los flujos críticos pasan: entrar con Google, registrar, presupuestos, pagos planificados, Panel, vaciar datos y cerrar
  sesión.
- Dos hallazgos nuevos de gravedad baja, sin bloquear el primer TestFlight. Están en
  `tickets/backlog/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md`, con su card cada uno.
- La card del lote D de Solo gastos pasó a done.
- Antes de subir hacen falta dos cosas. Jürgen despliega el esquema de iCloud del campo de Compartido, porque sin él el
  preflight frena la subida. Y el encargo de subida pasa la versión de 2.3 a 2.3.1.

Informe: `docs/qa/barrido-2-3-1-antes-primer-testflight/lista.md` · Tanda: `docs/qa/barrido-2-3-1-antes-primer-testflight/tanda.md`.
