Yala
# Tasas: lo que quedó afuera del lote de tasas 2.4
---
toca: Yala/Services/TransactionUpdateService.swift, Yala/Services/Metrics/MetricsService.swift, Yala/Services/ImportUndoService.swift, Yala/Services/AccountCurrencyMigrationService.swift, YalaTests/LoteL18Tasas/EntradaDeConversionSinRecalcularTests.swift, YalaTests/LoteRestosTasas/, qa/coverage/fx-conversion-persistence.json, qa/coverage/settings-currency-exchange.json, tickets/backlog/fx-repair-sweep-has-no-canary.md, tickets/done/fx-repair-sweep-has-no-canary.md, tickets/backlog/fx-repair-outside-boot-does-not-refresh-the-home-widget.md, tickets/done/fx-repair-outside-boot-does-not-refresh-the-home-widget.md, tickets/backlog/import-undo-restores-initial-balance-date-without-reconverting.md, tickets/done/import-undo-restores-initial-balance-date-without-reconverting.md, tickets/backlog/account-currency-migration-posts-rates-notice-twice.md, tickets/done/account-currency-migration-posts-rates-notice-twice.md, tickets/backlog/2026-12-08-restos-tasas-2-4.md, tickets/done/2026-12-08-restos-tasas-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-restos-de-tasas-2-4-barrido-1-1-con-ngl5
---

Lote chico de 2.4 (4 piezas, un PR): lo que quedó fuera del lote L18 «Tasas de cambio que se corrigen solas» (PR #1395). Jürgen autorizó encolarlo hoy (8-dic, Lima). No toca Grupos ni nada visible salvo que el widget de inicio se actualice a tiempo.

## Contexto y base
- Lee primero el cuerpo del PR #1395 (`gh pr view 1395 -R jur211296/Yala`): explica `ExchangeRateService.announceRatesPersisted`, el source-scan `EntradaDeConversionSinRecalcularTests` y por qué cada pieza quedó fuera.
- Parte de `origin/2.4` y rebasa una sola vez sobre `origin/2.4` justo antes de abrir tu PR, con el simulador apagado, sin esperar el CI ni el merge de nadie. Si el PR #1395 ya está en la base, mejor; si no, trabaja igual sobre lo que haya.
- Las piezas 2 y 3 usan archivos que trae el PR #1395 (los tickets `fx-repair-outside-boot-…` e `import-undo-…`, y la exención en `EntradaDeConversionSinRecalcularTests.swift`). Si al rebasar #1395 todavía no está en la base, haz el arreglo de código con su prueba igual, deja sin tocar esos tickets y la exención, y anótalo en «Saltado o asumido sin preguntar». No crees copias de esos tickets.

## 1. El barrido que corrige tasas 1:1 viejas no deja ningún dato de cuántas filas curó
Card `tablero-el-barrido-que-corrige-tasas-1-1-antigua-pnkt`. Ticket `tickets/backlog/fx-repair-sweep-has-no-canary.md` → done. El barrido `fxOneToOneRepairSweep.v2` (`TransactionUpdateService.swift`) no emite ningún canario. Que emita uno con el reparto que pide el ticket (curadas en el sitio, reabiertas, candidatas totales), con el mismo patrón que `MetricsService.canary(.fxRepairQueueStuck, …)`: un caso nuevo en `MetricsService.swift` (ahí vive el enum, línea ~377). Sin datos personales en el canario: solo conteos. Prueba con mutante en `YalaTests/LoteRestosTasas/`.

## 2. Reparar importes provisionales fuera del arranque no refresca el widget de inicio
Card `tablero-reparar-importes-provisionales-fuera-del-jz0c`. Ticket `fx-repair-outside-boot-does-not-refresh-the-home-widget` → done. Cuando `TransactionUpdateService` repara importes provisionales con la app abierta (fuera del arranque), el widget de inicio debe pedir su foto nueva, igual que ya lo hace un guardado de tasas desde el L18. Reutiliza el mismo camino que usa `announceRatesPersisted` para el widget; no inventes otro. Solo si se reparó alguna fila. Prueba con mutante.

## 3. Deshacer una importación devuelve la fecha del saldo inicial sin volver a convertirlo
Card `tablero-deshacer-una-importacion-devuelve-la-fec-cyka`. Ticket `import-undo-restores-initial-balance-date-without-reconverting` → done. `ImportUndoService.performUndo` restaura la fecha del saldo inicial sin reconvertir el importe. Que reconvierta en el mismo cuerpo, como exige el source-scan. Quita la exención de `ImportUndoService` en `YalaTests/LoteL18Tasas/EntradaDeConversionSinRecalcularTests.swift` y comprueba que el scan queda verde sin ella y rojo si quitas el arreglo. Prueba de comportamiento con mutante en `YalaTests/LoteRestosTasas/`.

## 4. Cambiar la divisa de una cuenta avisa dos veces que llegaron tasas nuevas
Card nueva `tablero-cambiar-la-divisa-de-una-cuenta-avisa-do-6wjf`. Ticket nuevo `tickets/backlog/account-currency-migration-posts-rates-notice-twice.md` → done (con la card enlazada). `AccountCurrencyMigrationService.swift:92` postea a mano `.yalaExchangeRatesUpdated` después de `fetchRates`. Con el L18, `fetchRates` ya avisa solo cuando guarda filas, así que el aviso sale doble. Quita el aviso manual solo si la base ya trae `announceRatesPersisted`; si no la trae (PR #1395 sin entrar), no lo quites: `BLOQUEANTE:` en el cierre. Prueba que cuenta un solo aviso por guardado, con mutante.

Ticket del lote: `tickets/backlog/2026-12-08-restos-tasas-2-4.md` → done.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar» (y «Lección», si aplica).
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Base.** `origin/2.4` existe y ya trae el lote L18 (PR #1395 mergeado el 8-dic). La rama del worktree nacía de `2.3.1`; se reapunta a `origin/2.4`. Así la pieza 4 sí puede quitar el aviso manual (no hay `BLOQUEANTE:`), y las piezas 2 y 3 tocan sus tickets y la exención.
2. **Pieza 1, forma del canario.** Un caso nuevo `fxRepairSweepOutcome` al final del enum. `detail` = `sealed fixed=F reopened=R candidates=C` al sellar (value = F+R) y `emptyStore` cuando no sella por store vacío (lo pide el AC del ticket). Solo conteos. No se emite canario en el aplazamiento por quiescencia ni en el fallo del fetch: el ticket no lo pide.
3. **Pieza 2, dónde va el refresco.** En el escritor (`updateProvisionalTransactions`), junto a `incrementDataVersion`, con `ExchangeRateService.shared.widgetRefresh(context)` —el mismo hook que usa `announceRatesPersisted`—, solo si cambió alguna fila y el guardado salió bien. Corre también en el arranque: `updateCache` funde peticiones y el arranque se beneficia igual. Con eso el orden de `ImportIntroSheet` (que refresca ANTES de reparar) queda cubierto sin tocar ese archivo, que está fuera del `toca:`.
4. **Pieza 3.** Una línea `transaction.recalculatePreferredCurrency(context: context)` tras `transaction.date = date`, sin `save()` nuevo; se retira la exención del detector.
5. **Pieza 4, prueba.** `prepareRates` gana un parámetro `service: ExchangeRateService? = nil` (nil = `.shared`) para inyectar un proveedor falso que guarde filas y contar los avisos en el centro por defecto. Sin cambio de comportamiento para los llamadores.
6. **Pruebas** en `YalaTests/LoteRestosTasas/`, una suite por pieza, cada una con su mutante.
