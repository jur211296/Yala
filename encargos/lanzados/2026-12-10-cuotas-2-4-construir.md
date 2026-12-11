Yala
# Cuotas 2.4: compras en cuotas con tarjeta de crédito, préstamos del banco en Planificados y los cuatro chips de Planificación (lote P04)
---
toca: Yala/Models/Cuotas24/, Yala/Models/ScheduledPayment.swift, Yala/App/Logic/Cuotas24/, Yala/App/Logic/CreditCardStatementLogic.swift, Yala/Services/CreditCardReminderScheduler.swift, Yala/App/Views/Planning/Cuotas24/, Yala/App/Views/Planning/PlanningView.swift, Yala/App/Views/Planning/ScheduledPaymentsView.swift, Yala/App/Views/Planning/ScheduledPaymentEditorView.swift, Yala/App/Views/Planning/ScheduledPaymentRowView.swift, Yala/App/Views/Planning/ScheduledPaymentDetailView.swift, Yala/App/ViewModels/ScheduledPaymentEditorViewModel.swift, Yala/App/ViewModels/ScheduledPaymentsViewModel.swift, Yala/App/Views/Records/TransactionDetailSheet.swift, Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/AccountLinkReemit.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, capability_manifest.json, supabase-staging.ddl, docs/RUNBOOK-staging-ddl.md, qa/cloud/README.md, qa/cloud/cuotas_2_4_columns.sql, qa/cloud/cuotas_2_4_rollback.sql, qa/cloud/cuotas_2_4-remote.sh, gateway/test/config.test.ts, gateway/test/manifest.capability.test.ts, Cloudkit Schemas/yala-development.ckdb, Cloudkit Schemas/yala_dev-development.ckdb, YalaTests/CloudSync/PersonalCloudKitSchemaParityTests.swift, YalaTests/CloudSync/AccountLineSyncTests.swift, Yala/Utils/L10n+Cuotas24.swift, Yala/Resources/*.lproj/Cuotas24.strings, YalaTests/Cuotas24/, YalaUITests/Cuotas24/, qa/coverage/cuotas-2-4.json, qa/coverage/scheduled-payments.json, capturas/2026-12-10-cuotas-2-4/, tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1
---

Construcción de 2.4, lote P04 del roadmap (tamaño L, un PR). Está en 2.4 por decisión de Jürgen en la ronda 2 del roadmap («En 2.4 entran … Cuotas y Préstamos con personas», con «GO al orden»). El **2026-12-10 (07:24 Lima, t2340u-1)** Jürgen eligió **todo lo recomendado** en las nueve decisiones de la segunda vuelta de maquetas (Cuotas y Metas). Con eso queda cerrado el diseño y este lote lo construye. Metas (P06) es otra sesión que espera a esta (`Yala/metas-2-4-construir`): no la hagas aquí.

Card: `tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1`. Enlaza el PR. Todo es **gratis**: cuotas, préstamos y metas, sin candados ni muro de pago (Jürgen, 9-dic, 19:38).

## Qué construir
La especificación es el ticket `tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md` (en `origin/2.4`): la sección «Segunda vuelta» (lo ya decidido, los hallazgos medidos y los escenarios) manda sobre «Cuotas (P04, recomendación A2)» en todo lo que se contradiga. Maquetas: https://claude.ai/artifact/PEFrKAsposvrs8jDtEcade (fuente `docs/propuestas/cuotas-metas-2-4-segunda-vuelta/index.html`; el mapa de **52 escenarios** del artifact es la lista de casos que este lote cubre con pruebas) y, para el cálculo, https://claude.ai/artifact/JuJaweDsosp1wch3PkeREf. Lo elegido el 10-dic, con su clave en la base del artifact:

| Decisión | Elegida (la recomendada) |
|---|---|
| `chips` | **A** fila desplazable como hoy: Presupuestos · Planificados (antes «Pagos planificados») · Cuotas · Metas. Este lote cambia el nombre y agrega Cuotas; el chip Metas lo agrega el lote de Metas |
| `registro_cuotas` | **C** los dos: desde el gasto («Pasar a cuotas», en `TransactionDetailSheet`) y desde el chip Cuotas, con el mismo formulario |
| `gasto_cuotas` | **A** la compra cuenta entera, en el gasto y el presupuesto del día de la compra; las cuotas no vuelven a contar como gasto |
| `prestamos_lugar` | **A** los préstamos del banco son una sección arriba de la lista de Planificados |

Ya decidido antes por Jürgen (no se reabre): **Cuotas** = compras en cuotas con tarjeta de crédito; en la tarjeta es una sola compra y cada mes su cuota suma a lo que toca pagar de la tarjeta; **no crean pagos planificados**. **Préstamos del banco** viven en Planificados con su avance y **sí crean** un pago planificado mensual (monto financiado, TEA, número de cuotas, primer vencimiento, método francés, la cuota del banco si es otra y su TCEA, «ya llevo pagadas», «sin intereses»; S/ 10,000 a TEA 18.5 % en 24 cuotas = S/ 494.88). Los préstamos entre personas son otra cosa (lote P05, ya construido): no los toques.

Hallazgos del ticket que este lote resuelve (no son decisiones):
- **El facturado de la tarjeta cambia:** `CreditCardStatementLogic` resta de «Facturado» lo que falta de cada compra en cuotas y lo muestra aparte («En cuotas, por venir»); el aviso de pago de la tarjeta (`CreditCardReminderScheduler`) dice qué cuotas incluye.
- **El interés de una cuota de tarjeta sube la deuda:** anótalo cada corte; la maqueta lo deja en la Bandeja para confirmar. Si no cabe en `toca:`, déjalo como propuesta en el cierre.
- Yala no tiene mes financiero configurable: «gasto del mes» es el mes del calendario. En el Flujo de caja el pago de la tarjeta es una fila informativa que no suma; con `gasto_cuotas: A` no hace falta línea nueva de cuotas.
- **Modelo nuevo y sync:** el modelo de la compra en cuotas va en `Yala/Models/Cuotas24/` (campos con valor por defecto; CloudKit lo exige) y los campos nuevos de `ScheduledPayment` son opcionales. Sync por iCloud (`.ckdb` de desarrollo + `pendingProductionDeploy` de `PersonalCloudKitSchemaParityTests`; **los `.ckdb` de producción no se editan**) y por el Modo Nube (molde del commit `a0537099be`: manifiesto con `"since"`, emisión, aplicación, reemisión; toma la siguiente versión libre de `SyncCapability.clientManifestVersion` al rebasar, que otro lote puede haberla usado). Hay que cubrir también «dos teléfonos» y «versión vieja del cliente».
- Quita del ticket «Espera la elección de Jürgen», reescribe la sección de Cuotas según la tabla de arriba, déjalo en `backlog` (lo cierra el lote de Metas) y cita la decisión de abajo. Si no se hizo ya, escribe en el ticket qué parte de P04 quedó fuera.

## Qué NO hay que tocar
- Metas, reparto, Flujo de caja de metas y la tasa de ahorro: son del lote P06. Tampoco `CashFlowPlanViewModel` ni la ficha de Personas (préstamos con personas y ventas en cuotas): si hace falta, `BLOQUEANTE:` con el archivo.
- Nunca borres ni cambies de tipo un campo que ya está en producción. Nada de Pro ni de límites.
- **Ningún despliegue.** CloudKit (Production), Supabase (la migración de `qa/cloud/`), Worker y gateway los despliega solo Dan (Jürgen lo autorizó el 9-dic). Déjalo escrito en el repo con su rollback y su script de aplicación y lístalo en el cierre bajo «Para Dan» (archivo, orden DDL → Worker → app, cómo se comprueba). **La app tiene que ser compatible con un servidor sin las columnas nuevas:** la compra en cuotas funciona en el teléfono y por iCloud, y el Modo Nube no se rompe para quien tenga una versión anterior. Un despliegue que falte es un **BLOQUEANTE para Dan** (frena la subida a TestFlight), no para el merge.
- Dinero y fechas: el mes es un intervalo que cierra en 23:59:59 (`-1s` de `CLAUDE.md`); la cuota se calcula en céntimos y la última absorbe el residuo.

## Cómo se sabe que está bien
- Los criterios 1 al 6, el 11 y el 12 del ticket (cuota S/ 494.88 e interés total S/ 1,877.09; cuota del banco y TCEA; sin intereses con residuo; el pago de una cuota registra un solo gasto; la compra en cuotas dentro del pago de la tarjeta y de su aviso; cuotas y préstamos en un segundo dispositivo) y los escenarios del artifact que sean de este lote, cada uno con su prueba y su mutante en rojo (`YalaTests/Cuotas24/`); XCUITest en `YalaUITests/Cuotas24/` con datos sembrados por `-uitest-*`: pasar un gasto a cuotas desde Registros y desde el chip, el préstamo del banco en Planificados.
- Pasa por el **revisor con checklist** (dinero, sync y migración) y por el paso 4 bis de `/gate`: deja la lista de lo que cambia en dinero, modelo y servidor.
- Capturas en `capturas/2026-12-10-cuotas-2-4/` (claro, oscuro y AX5) junto a la maqueta.
- Device-QA: simulador con Yala Dev para todo; en el iPhone 14 (cuenta REAL de Jürgen) solo una compra en cuotas `PRUEBA-…` con tarjeta de prueba, borrada antes de cerrar y listada; no cambies ninguna tarjeta ni cuenta real.
- Corre `YalaTests` entera una sola vez al final.
- Cierre, bajo «Para Dan»: el esquema de iCloud nuevo en Production, la migración del Modo Nube y el orden; recuerda que `scripts/asc-preflight.sh` frena la subida a TestFlight mientras haya campos en `pendingProductionDeploy`.

## Decisión citada
Jürgen, 2026-12-10, t2340u-1, sobre las maquetas de la segunda vuelta (https://claude.ai/artifact/PEFrKAsposvrs8jDtEcade): «Todas las recomendadas» en las nueve decisiones. Antes: ronda 2 del roadmap 2.4 (Cuotas entra en 2.4) y t2329u (9-dic): cuotas, préstamos y metas son gratis.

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

## Paso 0 — decisiones (resueltas en semi; la 1 la contestó el bot de Frank a las 12:55)

1. **Dónde vive la compra en cuotas** → campos opcionales del gasto (`TransactionItem`: `installmentCount`,
   `installmentAnnualRate`, `installmentFirstDueDate`). Sin modelo nuevo: un modelo nuevo pedía `SwiftDataConfiguration`
   y, en Modo Nube, una tabla nueva y seis archivos del motor fuera del `toca:`. El bot amplió el `toca:` a
   `TransactionItem.swift` (solo propiedades nuevas opcionales). Desde el chip, el formulario crea el gasto en la fecha de
   la compra. `Yala/Models/Cuotas24/` queda sin usar.
2. **Préstamo del banco** → cuatro opcionales en `ScheduledPayment` (`loanPrincipal`, `loanAnnualRate`,
   `loanInstallmentCount`, `loanFirstDueDate`). `amount` sigue siendo la cuota que se paga (calculada o la del banco);
   «cuota del banco» = `amount` distinto de la calculada → TCEA. La cuota que toca = meses entre el primer vencimiento y
   `nextDueDate` + 1; `endDate` = última cuota, así el pago se apaga solo al pagarla (lógica existente).
3. **Modo Nube** → 7 columnas `since: 16` (empezó en 15; al abrir el PR, el #1429 —límite de presupuestos, ya en
   auto-merge— también tomaba la 15, y se subió a la libre antes de mergear para que no compartan versión), con
   apunte POR COLUMNA (molde v8) y reemisión al subir. Tasa como `rate` (escala 8). Servidor preparado en `qa/cloud/`, sin
   desplegar (Dan).
4. **iCloud** → campos en los `.ckdb` de desarrollo + `pendingProductionDeploy`. Producción no se toca.
5. **Estado de cuenta** → `Statement` gana `upcomingInstallments` («En cuotas, por venir»); «Facturado» resta lo que aún
   no factura cada compra en cuotas. Se calcula sobre el capital (lo que la deuda de Yala refleja). La fila nueva en la
   ficha de la tarjeta (`HojaCuentaTarjetaEstado`, fuera del `toca:` y tocada por un PR abierto) queda como propuesta; el
   dato se ve en el chip Cuotas por tarjeta.
6. **Aviso de la tarjeta** → añade «Incluye: Celular (4 de 10)…» con las cuotas que caen en ese pago.
7. **Interés de la cuota de tarjeta en la Bandeja** → fuera (`InboxDraft` y su servicio no están en el `toca:`):
   propuesta en el cierre.
8. **Fuera de este lote, con ticket**: pagar por adelantado / cancelar toda la deuda, devolución, editar el monto de una
   cuota, importar «cuota 3/10» desde el correo, adelanto parcial y refinanciación de préstamos, aviso de planificado
   «Pagar Visa» duplicado, «Préstamo recibido». Son escenarios del artifact que piden modelo o flujo propio.
9. **Textos** → tabla propia `Cuotas24` en los 16 idiomas.
10. **Aviso de `lanzar-sesion` sobre `gateway/test/config.test.ts`**: la otra sesión es de octubre; el cambio aquí es
    subir el número de versión del manifiesto, como cada lote de columnas. Se toca y se dice en el cierre.
