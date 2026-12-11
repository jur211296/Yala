Yala
# Ventas en cuotas 2.4: lo que te pagan en cuotas por algo que vendiste, dentro de Cuotas con un segmento «Compras · Ventas» y la persona opcional
---
toca: Yala/Models/Cuotas24/, Yala/App/Logic/Cuotas24/, Yala/App/Logic/VentasEnCuotas24/, Yala/App/Views/Planning/Cuotas24/, Yala/App/Views/Planning/VentasEnCuotas24/, Yala/App/Views/Planning/ScheduledPaymentsView.swift, Yala/App/Views/Compartido/CompartidoPersonCard.swift, Yala/App/Views/Compartido/CompartidoPersonDetailView.swift, Yala/App/Views/Compartido/PrestamosFicha.swift, Yala/App/Views/Compartido/PrestamosHojas.swift, Yala/App/Views/Compartido/PrestamosTexto.swift, Yala/App/Logic/Prestamos/PrestamosLogic.swift, Yala/App/Logic/Prestamos/PrestamosEnFlujo.swift, Yala/App/Logic/Prestamos/PrestamosEnEstadisticas.swift, Yala/App/ViewModels/FinancialReportViewModel.swift, Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/Services/Groups/GroupSettlementReminderService.swift, Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/AccountLinkReemit.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, capability_manifest.json, supabase-staging.ddl, docs/RUNBOOK-staging-ddl.md, qa/cloud/README.md, qa/cloud/ventas_cuotas_2_4_columns.sql, qa/cloud/ventas_cuotas_2_4_rollback.sql, qa/cloud/ventas_cuotas_2_4-remote.sh, gateway/test/config.test.ts, gateway/test/manifest.capability.test.ts, Cloudkit Schemas/yala-development.ckdb, Cloudkit Schemas/yala_dev-development.ckdb, YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift, YalaTests/CloudSync/AccountLineSyncTests.swift, Yala/Utils/L10n+VentasEnCuotas24.swift, Yala/Resources/*.lproj/VentasEnCuotas24.strings, YalaTests/VentasEnCuotas24/, YalaUITests/VentasEnCuotas24/, qa/coverage/ventas-en-cuotas-2-4.json, capturas/2026-12-10-ventas-en-cuotas-2-4/, tickets/backlog/2026-12-09-ventas-en-cuotas-2-4.md, tickets/done/2026-12-09-ventas-en-cuotas-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-ventas-en-cuotas-lo-que-te-pagan-en-cuot-nbvk
depende: Yala/cuotas-2-4-construir, Yala/prestamos-personas-2-4
---

Construcción de 2.4 (un PR, tamaño L). Idea de Jürgen del 2026-12-09 (t2334u): vender algo (un iPhone) en cuotas y combinarlo, sin obligar, con préstamos con personas. Eligió la opción C y dijo «Entra en 2.4» (t2335u). El **2026-12-10 (07:24 Lima, t2340u-2)** eligió **C2 + A + A + A + A**. **Ojo: la recomendación de la sesión de maquetas era C1** (sección «Te pagan» dentro de la misma lista de Cuotas); Jürgen eligió **C2**, el segmento «Compras · Ventas». Esto cambia la pantalla de Cuotas, no el resto.

Card: `tablero-ventas-en-cuotas-lo-que-te-pagan-en-cuot-nbvk`. Enlaza el PR. Todo gratis, sin candados (Jürgen, 9-dic).

## De dónde parte
Esta función vive **dentro de Cuotas** (lote P04, `Yala/cuotas-2-4-construir`) y usa la ficha de la persona de Préstamos con personas (lote P05, `Yala/prestamos-personas-2-4`, PR #1426); por eso el `depende:` (la sesión empieza cuando esas dos cerraron). No esperes su merge ni su CI: parte de `origin/2.4`; si el PR de Cuotas (rama `encargo/<fecha>-cuotas-2-4-construir`, búscala con `git branch -r`) o el de Préstamos (`encargo/2026-12-10-prestamos-personas-2-4`) aún no entró, crea tu worktree sobre sus ramas y rebasa **una sola vez** sobre `origin/2.4` antes de abrir el tuyo. Si al empezar no existe todavía ni la pantalla de Cuotas ni la ficha con «Le presté», **no construyas esas piezas**: escribe `BLOQUEANTE:` con lo que falta y cierra con checkpoint (el destrabe lo retoma).

## Qué construir
La especificación es el ticket `tickets/backlog/2026-12-09-ventas-en-cuotas-2-4.md` (en `origin/2.4`), con sus 15 criterios y sus pruebas previstas; maquetas: https://claude.ai/artifact/8UwWtUAt1yixkSgA8CKBLC (fuente `docs/propuestas/ventas-en-cuotas-2-4/index.html`). Lo elegido el 10-dic:

| Decisión | Elegida | Nota |
|---|---|---|
| `propuesta` | **C2** segmento «Compras · Ventas» en Cuotas | La recomendación era C1. Con C2 no hay sección «Te pagan» mezclada en la lista: arriba de Cuotas hay un segmento; «Compras» es lo de P04 sin cambios y «Ventas» muestra las ventas |
| `ingreso` | **A** cada venta elige si cuenta como ingreso; por defecto «Ingreso» (la otra opción: «Me están devolviendo») | |
| `ingreso_cuando` | **A** cada cuota, cuando la cobras | |
| `persona` | **A** se elige en el alta (opcional) y la ficha de la persona la lee | no crea grupo de dos ni préstamo |
| `recordatorio` | **A** igual que préstamos | aviso el día de cada cuota a las 9:00, nivel «Te conviene saber», solo para quien vende |

Adapta el ticket a C2 (reescribe las secciones «Qué cambia para la persona → Lista de Cuotas» y «Qué se toca» con el segmento; los dos números de arriba «Pagas en dic» y «Te pagan en dic» van dentro de cada segmento según corresponda; el alta sigue siendo «＋ Compra o venta en cuotas» con «Compré | Vendí»; el hero de Planificados, el Flujo de caja, la ficha de la persona, el Panel («Te deben por ventas» **fuera** del saldo total) y las estadísticas quedan como en el ticket). Quita «Espera la elección de Jürgen», cita la decisión y pasa el ticket a `tickets/done/` al cerrar. Los criterios 1 al 15 del ticket siguen valiendo; el 2, el 8, el 9 y el 13 se redactan para el segmento «Ventas».
- **Modelo y sync:** lo que el ticket describe sobre el modelo de Cuotas (sentido compra | venta, modo ingreso | devolución, persona opcional, lo cobrado por cuota) con valores por defecto; sync por iCloud (`.ckdb` de desarrollo + `pendingProductionDeploy`; producción no se edita) y por el Modo Nube (molde del commit `a0537099be`; siguiente versión libre de `clientManifestVersion`). Cobros: cada cuota crea un pago planificado con `transactionType = "income"`.
- La venta **no** crea `SplitExpense` ni `SplitSettlement`; la otra persona no ve la venta en su Yala.

## Qué NO hay que tocar
- Lo ya construido de Cuotas (compras con tarjeta, préstamos del banco), de Préstamos con personas y de Metas, salvo el gancho mínimo que pide el segmento y la ficha. Nada de Pro.
- Nunca borres ni cambies de tipo un campo que ya está en producción.
- **Ningún despliegue.** CloudKit (Production), Supabase, Worker y gateway los despliega solo Dan. Déjalo escrito con su rollback y script y lístalo en el cierre bajo «Para Dan» (DDL → Worker → app, cómo se comprueba). **La app debe ser compatible con un servidor sin las columnas nuevas** (la venta funciona en el teléfono y por iCloud). Un despliegue faltante es un **BLOQUEANTE para Dan**, no para el merge.
- Dinero y fechas: cuota en céntimos con la última absorbiendo el residuo (1,000.00 en 3 = 333.33, 333.33, 333.34); el día 1 a medianoche no cuenta en dos meses (`CLAUDE.md`).
- Si algo necesario queda fuera del `toca:`, `BLOQUEANTE:` con el archivo.

## Cómo se sabe que está bien
- Los 15 criterios del ticket, cada uno con su prueba y su mutante en rojo (`YalaTests/VentasEnCuotas24/`: reparto con residuo, estado de cada cuota en el borde de medianoche, ingreso por cobro y exclusión de la devolución, «Te pagan en dic» con atrasados, saldo de la persona con venta y préstamo, Panel sin la venta en el saldo total) y XCUITest en `YalaUITests/VentasEnCuotas24/` (anotar una venta con persona desde Cuotas, cobrar una parte, verla en la ficha con el mismo saldo).
- Pasa por el **revisor con checklist** y el paso 4 bis de `/gate` (dinero, sync, migración, avisos).
- Capturas en `capturas/2026-12-10-ventas-en-cuotas-2-4/` (claro, oscuro, AX5) junto a la maqueta C2.
- Device-QA: simulador con Yala Dev (el aviso del día de la cuota y el cobro por la Bandeja); en el iPhone 14 (cuenta REAL) solo una venta `PRUEBA-…` sin persona real, borrada antes de cerrar y listada; nada en Compartido ni en grupos.
- Corre `YalaTests` entera una sola vez al final.

## Decisión citada
Jürgen, 2026-12-10, t2340u-2: «En Yala 2.4 · ventas en cuotas · opción C: Elijo C2 + A+A+A+A». Antes: t2334u (idea) y t2335u («Entra en 2.4», opción C).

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

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Qué es una venta en el modelo.** Un `ScheduledPayment` de ingreso, mensual, con 5 campos opcionales nuevos
   (`saleTotal`, `saleInstallmentCount`, `saleFirstDueDate`, `saleCountsAs`, `salePersonZoneID`). Mismo molde que el
   préstamo del banco de P04. Un `@Model` nuevo pediría `SwiftDataConfiguration`, migración y tabla nueva en Modo Nube.
   ⇒ amplía el `toca:` a `Yala/Models/ScheduledPayment.swift` (y a `YalaTests/CloudSync/NonFiniteMoneyApplyTests.swift`
   si la columna de dinero lo pide). Decidido sin consultar.
2. **Lo cobrado** = suma de los registros de ingreso enlazados (`scheduledPaymentID == venta.id`). Se reparte en
   cascada por cuotas en orden. `nextDueDate`/`amount`/`isActive` los rehace `reconciliar` tras cada cobro y al cargar
   Cuotas, Planificados y el Panel (corrige el avance automático de `processDuePayments` ante un cobro parcial).
3. **Modo Nube v18** (#1434 de Metas toma la v17, abierto). Columnas `sale_total` (numeric), `sale_installment_count`
   (int), `sale_first_due_date` (timestamptz), `sale_counts_as` (text), `sale_person_zone_id` (text).
4. **«Me están devolviendo»**: el cobro es ingreso en saldos y se excluye de Estadísticas por
   `PrestamosEnEstadisticas.filas` (mismo camino que los préstamos con personas).
5. **Aviso**: el del pago planificado genérico se apaga en la venta (`notifyOnDueDate = false`); el suyo va a las 9:00
   del día de la cuota con el nivel de préstamos, por `GroupSettlementReminderService`.
6. **«Una parte pasa a la última cuota»** (opcional en el ticket): fuera. La parte cobrada se queda en la cuota que toca.
