---
id: fx-repair-sweep-has-no-canary
status: done
priority: low
area: "currency, telemetría"
created: 2026-09-08
updated: 2026-12-08
source: hallazgo de camino en chat-rows-sealed-before-the-fix-have-no-repair-path (2026-09-08)
card: tablero-el-barrido-que-corrige-tasas-1-1-antigua-pnkt
---

# El barrido que rebobina tasas no deja ni un canario

## Qué pasa

`TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded` corrige tasas de transacciones en todo
el parque instalado, y lo único que deja es un `print` bajo `#if DEBUG`. Su gemelo de la misma
función —el reparador de la cola— sí emite (`MetricsService.canary(.fxRepairQueueStuck, …)` con
`skipped`/`futile`).

Consecuencia: **no hay forma de saber si el rebobinado sirvió de algo.** Ni cuántas filas había
dañadas de verdad, ni cuántas se curaron en el sitio, ni cuántas volvieron a la cola, ni en cuántos
dispositivos el barrido se selló sin haber visto corpus. El ticket que lo pidió
(`chat-rows-sealed-before-the-fix-have-no-repair-path`) preguntaba «qué corpus alcanza», y hoy eso
solo lo responde un device-QA de una instalación.

## Por qué importa más que en un barrido normal

Es one-shot: si se selló mal en una parte del parque, no hay segunda oportunidad y tampoco señal de
que haya pasado. Un canario es lo único que distinguiría «no había nada que curar» de «nunca llegó a
mirar».

## Criterio de hecho (AC)

- [x] El barrido emite un canario con el reparto: curadas en el sitio, reabiertas, candidatas totales.
- [x] Emite también el caso de «no sellado por falta de corpus», que es el que avisaría de un sellado
      prematuro sistemático.
- [x] El caso nuevo va **al final** del enum de canarios, no en medio: su posición se lee fuera.

## Medido en 2.1 (triage 2026-10-08)

- `TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded` sigue sin `MetricsService`: solo `print` bajo `#if DEBUG` (incluido el «store sin transacciones; el barrido se reintenta»).
- Sigue colgando de `AppBootstrapper.loadExchangeRates`, justo antes de `updateProvisionalTransactions`.

Triage 2026-10-08: abierto · low → low · el barrido one-shot sigue sin canario; es telemetría, no un daño visible.

## Lote L18 (2026-12-08): no entra, espera una decisión

El canario necesita un caso nuevo en `MetricsService` (al final del enum), y ese archivo queda fuera del `toca:` del lote. Se dejó como BLOQUEANTE en el cierre del lote para que Jürgen decida si se amplía el `toca:` o va en un lote propio. No se tocó código.

## Hecho (lote restos de tasas 2.4, 2026-12-08)

Canario nuevo `fxRepairSweepOutcome`, al final de `MetricsCanary`. Solo conteos:

- al sellar, `sealed fixed=F reopened=R candidates=C` (value = F + R): una vez por dispositivo;
- sin sellar por store vacío, `emptyStore` (value 0): cada arranque hasta el primer registro.

El nombre pasa la forma que valida el gateway (`NAME_RE`) y no hay lista cerrada de canarios: no hace falta despliegue.
Pruebas: `YalaTests/LoteRestosTasas/CanarioDelBarridoUnoAUnoTests` (5 casos, con el spool real de `MetricsService`),
mutantes verificados: quitar cada emisión y contar mal las candidatas.
