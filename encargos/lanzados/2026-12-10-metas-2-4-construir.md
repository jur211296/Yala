Yala
# Metas 2.4: ahorros con metas atadas a tus cuentas, reparto de lo que entra y «Para metas» en el Flujo de caja (lote P06)
---
toca: Yala/Models/Metas24/, Yala/Models/Account.swift, Yala/App/Logic/Metas24/, Yala/App/Views/Planning/Metas24/, Yala/App/Views/Planning/PlanningView.swift, Yala/App/Views/Accounts/AccountLineSheets.swift, Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/App/Views/Reports/CashFlow/Metas24/, Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/AccountLinkReemit.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, capability_manifest.json, supabase-staging.ddl, docs/RUNBOOK-staging-ddl.md, qa/cloud/README.md, qa/cloud/metas_2_4_tables.sql, qa/cloud/metas_2_4_rollback.sql, qa/cloud/metas_2_4-remote.sh, gateway/test/config.test.ts, gateway/test/manifest.capability.test.ts, Cloudkit Schemas/yala-development.ckdb, Cloudkit Schemas/yala_dev-development.ckdb, YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift, YalaTests/CloudSync/AccountLineSyncTests.swift, Yala/Utils/L10n+Metas24.swift, Yala/Resources/*.lproj/Metas24.strings, YalaTests/Metas24/, YalaUITests/Metas24/, qa/coverage/metas-2-4.json, capturas/2026-12-10-metas-2-4/, tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md, tickets/done/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md, tickets/backlog/savings-tracking.md, tickets/done/savings-tracking.md
esfuerzo: high
cierre: cierra-sola
card: tablero-seguimiento-de-ahorros-con-metas-rhvi
depende: Yala/cuotas-2-4-construir
---

Construcción de 2.4, lote P06 del roadmap (tamaño L, un PR). Está en 2.4 por decisión de Jürgen en la ronda 3 del roadmap («En 2.4 entran Ahorros con metas», «entra en 2.4», con «GO al orden»). El **2026-12-10 (07:24 Lima, t2340u-1)** eligió **todo lo recomendado** en las nueve decisiones de la segunda vuelta de maquetas: el diseño queda cerrado y este lote lo construye. Va **después** del lote de Cuotas (`Yala/cuotas-2-4-construir`, por eso el `depende:`): comparten `PlanningView` (los chips), el cálculo de interés y la pieza del Flujo de caja. No esperes su PR ni su CI: parte de `origin/2.4`; si el PR de Cuotas aún no entró, crea tu worktree sobre su rama (`encargo/<fecha>-cuotas-2-4-construir`, búscala con `git branch -r`) y rebasa **una sola vez** sobre `origin/2.4` antes de abrir el tuyo (lo ya entrado se salta como «previously applied»).

Card: `tablero-seguimiento-de-ahorros-con-metas-rhvi`. Enlaza el PR. Todo es **gratis**, sin candados ni límite de metas (Jürgen, 9-dic, 19:38: sustituye el «dos metas gratis» de la primera vuelta; no agregues `ProFeature` ni `FeatureGateService`).

## Qué construir
La especificación es el ticket `tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md`: la sección «Segunda vuelta» (lo ya decidido, los hallazgos y los 52 escenarios) manda sobre «Ahorros (P06, recomendación A1)» en todo lo que se contradiga. Maquetas: https://claude.ai/artifact/PEFrKAsposvrs8jDtEcade (fuente `docs/propuestas/cuotas-metas-2-4-segunda-vuelta/index.html`; el mapa de **52 escenarios** es la lista de casos de este lote). Lo elegido el 10-dic, todo lo recomendado:

| Decisión | Elegida |
|---|---|
| `chips` | **A** fila desplazable: Presupuestos · Planificados · Cuotas · Metas. Este lote agrega el chip **Metas** (los otros los dejó el lote de Cuotas) |
| `metas_base` | **A** el dinero de las metas sale del saldo acumulado de sus cuentas y luego de lo que entra |
| `reparto` | **A** monto fijo (cuánto de lo que entra va a cada meta) |
| `reparto_cuando` | **A** solo, al entrar el dinero (sin propuesta que confirmar en la Bandeja) |
| `saldo_baja` | **A** si la cuenta baja por un gasto ajeno, primero se descuenta lo sin asignar y luego la app pregunta |
| `metas_flujo` | **A** línea «Para metas» en el Flujo de caja que resta |

Ya decidido antes por Jürgen (no se reabre): una **cubeta es una cuenta**: cada meta se ata a una o varias cuentas y lo que entra en ellas llena las metas (9-dic, 17:28). Metas con nombre, objetivo y fecha opcional; «llegas en abril de 2027» sale del Flujo de caja; bolsillo con Agregar, Retirar y Usar (el gasto «de la meta» no cuenta en el presupuesto del mes); cuentas de ahorro y depósitos a plazo con TREA (interés proyectado y botón «Registrar interés»); tasa de ahorro del mes arriba. Compartir una meta con un Grupo queda **fuera** (variante para después).
- **Modelo nuevo y sync:** modelo `Meta` (y su reparto) en `Yala/Models/Metas24/`, con valores por defecto; `Account` gana TREA y vencimiento opcionales. Sync por iCloud (`.ckdb` de desarrollo + `pendingProductionDeploy`; los `.ckdb` de producción no se editan) y por el Modo Nube (molde del commit `a0537099be`; tabla nueva en el servidor; toma la siguiente versión libre de `SyncCapability.clientManifestVersion` al rebasar). Cubre «dos teléfonos» y «versión vieja del cliente».
- Quita del ticket «Espera la elección de Jürgen», reescribe «Ahorros» con la tabla de arriba, cita la decisión y, como este lote cierra el ticket (el de Cuotas ya está construido), pásalo a `tickets/done/`. Pasa `tickets/backlog/savings-tracking.md` a `tickets/done/` con una línea que diga que lo absorbe este lote.

## Qué NO hay que tocar
- Cuotas, préstamos del banco, el facturado de la tarjeta y los chips que no son Metas: son del lote anterior.
- Nunca borres ni cambies de tipo un campo que ya está en producción. Nada de Pro.
- **Ningún despliegue.** CloudKit (Production), Supabase (tabla nueva en `qa/cloud/`), Worker y gateway los despliega solo Dan (Jürgen lo autorizó el 9-dic). Déjalo escrito con su rollback y su script, y lístalo en el cierre bajo «Para Dan» (archivo, orden DDL → Worker → app, cómo se comprueba). **La app debe funcionar con un servidor sin la tabla:** las metas viven en el teléfono y viajan por iCloud, y el Modo Nube no se rompe para una versión anterior. Un despliegue faltante es un **BLOQUEANTE para Dan** (frena TestFlight), no para el merge.
- Dinero y fechas: el mes cierra en 23:59:59 (`-1s` de `CLAUDE.md`); repartos en céntimos, sin perder uno.
- Si algo necesario queda fuera del `toca:`, `BLOQUEANTE:` con el archivo.

## Cómo se sabe que está bien
- Los criterios 7, 9, 10, 11 y 12 del ticket (una meta atada a una cuenta sube cuando sube el saldo; «Usar» baja la meta y no suma en el presupuesto; el interés proyectado no cambia ningún saldo hasta «Registrar interés»; viajan a un segundo dispositivo; fechas) con el 8 **descartado** (no hay límite de metas), más los escenarios del artifact que sean de este lote, cada uno con prueba y mutante en rojo (`YalaTests/Metas24/`); XCUITest en `YalaUITests/Metas24/`: crear una meta atada a una cuenta, que lo que entra la llene, y «para metas» en el Flujo de caja.
- Pasa por el **revisor con checklist** y el paso 4 bis de `/gate` (dinero, sync, migración): deja la lista de lo que cambia en dinero, modelo y servidor.
- Capturas en `capturas/2026-12-10-metas-2-4/` (claro, oscuro, AX5) junto a la maqueta.
- Device-QA: simulador con Yala Dev; en el iPhone 14 (cuenta REAL de Jürgen) solo una meta `PRUEBA-…` atada a una cuenta de prueba, borrada antes de cerrar y listada; no toques ninguna cuenta ni saldo real.
- Corre `YalaTests` entera una sola vez al final.
- Cierre, bajo «Para Dan»: esquema de iCloud nuevo en Production, tabla y manifiesto del Modo Nube y su orden.

## Decisión citada
Jürgen, 2026-12-10, t2340u-1, sobre las maquetas de la segunda vuelta: «Todas las recomendadas» en las nueve decisiones. Antes: ronda 3 del roadmap 2.4 (Ahorros con metas entra en 2.4) y t2329u (9-dic): cuotas, préstamos y metas son gratis.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance; nada de bucles de 10 min ni comandos que queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir el PR; nunca esperes el CI ni el merge de otro PR. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices; no conectes ni desconectes integraciones reales; ningún pago real. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante.
- Textos nuevos en los 16 idiomas, en español neutro latinoamericano el de `es-419`. Fechas: el mes es un intervalo que cierra en 23:59:59 (regla de fechas del `CLAUDE.md`).
- Tickets por archivo. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano, con capturas junto a la maqueta. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nadie va a contestar preguntas durante la sesión (Jürgen no puede): ante una duda o un menú, elige la opción recomendada, sigue y anótalo en «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi; las de alcance, con el bot dueño)

1. **Base**: el PR de Cuotas (1431) no ha entrado → worktree sobre `origin/encargo/2026-12-10-cuotas-2-4-construir`; un solo rebase sobre `origin/2.4` antes del PR. No se espera a 1429 ni a 1431 (bot, 10-dic).
2. **Alcance fuera del `toca:`** (BLOQUEANTE consultado, bot elige A): se suman `Yala/Utils/SwiftDataConfiguration.swift`, `MigrationWorkExecutor.swift`, `SyncMerkle.swift`, `SyncIdentityService.swift`, `SyncIdentity.swift`, `SyncApplyEngine.swift`, `MigrationSnapshotUploader.swift`, `Yala/Seed/DevSeedService.swift`, el borrado de datos, `Yala/App/ViewModels/BudgetsViewModel.swift`, `Yala/Models/TransactionItem.swift` (campo `metaRef`, aditivo) y las pruebas de paridad `CloudSyncSchemaParityTests`, `EntityApplyParityTests`, `CloudSyncWiredEntitiesTests` (solo agregar). Nada más sin volver a consultar.
3. **Modelo**: una entidad nueva `Meta` (nombre, objetivo, fecha, monto al mes, cuentas, apartado inicial y movimientos manuales en JSON). Los movimientos van dentro de la meta y no en otra entidad: una sola entidad que cablear; riesgo aceptado: dos teléfonos editando la MISMA meta sin conexión se pisan (último gana).
4. **El reparto se deriva, no se guarda**: lo que entra a una cuenta de metas se reparte al calcular, desde el historial. Así no hay doble reparto entre teléfonos ni hace falta enganchar el guardado de registros (fuera del `toca:`).
5. **Monto fijo «al mes»**: con dos ingresos en un mes, el segundo completa lo que le falte a cada meta. Si entra menos que la suma, se llena en el orden de la lista de metas.
6. **No reparten**: ajustes de saldo, transferencias entre dos cuentas de metas, el interés registrado (va en proporción) y lo fechado en el futuro.
7. **«¿De qué meta salen?»** sale en el chip Metas cuando lo sin asignar de una cuenta queda negativo (sin aviso push: el guardado del gasto está fuera del `toca:`).
8. **«Usar»** marca el gasto con `metaRef` y el presupuesto lo excluye. Estadísticas y «gasto del mes» no se tocan en este lote (propuesta en el cierre).
9. **Divisa**: la meta va en la divisa preferida; cada cuenta aporta convertida al tipo del día.
10. **TREA**: año de 360 días para el depósito a plazo (como la SBS); interés mensual con TEM = (1+TREA)^(1/12) − 1.
11. **Panel** («de esto, S/ … está en metas») queda fuera: no está en el `toca:`. Propuesta en el cierre.
12. **Esquema de iCloud** solo a Development (`.ckdb` de desarrollo + `pendingProductionDeploy`).
13. **Segunda ampliación del `toca:`** (BLOQUEANTE consultado, bot elige A): `gateway/src/sync/manifest.ts` y `gateway/src/sync/routes.ts`. Una tabla nueva necesita `since` por ENTIDAD y que el Worker la salte en el pull y en el Merkle para clientes de nivel menor (si no, el root del Merkle diverge en toda la flota 2.3). El test (`gateway/test/manifest.capability.test.ts`) cubre un cliente v16 (root y pull sin `savings_goals`) y uno nuevo que sí las recibe. Nada desplegado.
