Yala
# Presupuestos y avisos con IA 2.4, lote 4: la regla del límite viaja por el Modo Nube, «≈» donde falta y «Ajustar a S/ X» abre el editor
---
toca: Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/AccountLinkReemit.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, capability_manifest.json, supabase-staging.ddl, docs/RUNBOOK-staging-ddl.md, qa/cloud/README.md, qa/cloud/g42_01_budget_limit_rule.sql, qa/cloud/g42_01_rollback.sql, qa/cloud/g42_01-remote.sh, gateway/test/config.test.ts, gateway/test/manifest.capability.test.ts, YalaTests/CloudSync/AccountLineSyncTests.swift, YalaTests/PresupuestosIALimiteNube/, YalaUITests/PresupuestosIALimiteNube/, Yala/App/Logic/LimiteDelPresupuesto/, Yala/App/Logic/PrediccionGasto/PrediccionGastoVistas.swift, Yala/App/Logic/PrediccionGasto/PrediccionGastoEntrada.swift, Yala/App/Views/Planning/Components/BudgetRemainingViews.swift, Yala/App/Views/Planning/BudgetRowView.swift, Yala/App/Views/Planning/BudgetChartsView.swift, Yala/App/Views/Planning/BudgetDetailView.swift, Yala/App/Views/Panel/BudgetWidgetRow.swift, Yala/App/Views/Panel/BudgetsWidget.swift, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/ViewModels/BudgetsViewModel.swift, Yala/Services/NotificationService.swift, Yala/Utils/L10n+PresupuestosIALimiteNube.swift, Yala/Resources/*.lproj/PresupuestosIALimiteNube.strings, qa/coverage/presupuestos-ia-limite.json, qa/coverage/budgets.json, qa/coverage/cloud-sync-capture.json, capturas/2026-12-10-presupuestos-ia-lote-4/, tickets/done/budget-tied-to-income-or-expense.md
esfuerzo: high
cierre: cierra-sola
card: tablero-presupuesto-que-se-adapta-a-tus-ingresos-ro56
---

Construcción de 2.4, lote 4 de «Presupuestos y avisos con IA» (un PR, tamaño M). Es el resto que dejaron abierto los lotes 2 y 3. Jürgen respondió «Si» el 2026-12-10 (07:24 Lima, t2340u-3) a encolar este lote chico, y pidió resolver los tres detalles con lo recomendado.

Cards: `tablero-presupuesto-que-se-adapta-a-tus-ingresos-ro56` (la regla del límite) y la del lote madre `tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw`. Enlaza el PR en las dos.

**Este lote pasa por el revisor con checklist** (dinero, sincronización y migración de servidor): al abrir el PR, deja la lista de lo que cambia en dinero, en el modelo y en el servidor.

## De dónde parte (léelo antes de empezar)
El código de la regla del límite (`Budget.limitRule`, `Budget.limitRulePercent`, `Yala/App/Logic/LimiteDelPresupuesto/`) vive en el PR #1423 (lote 2, rama `encargo/2026-12-09-presupuestos-ia-2-4-lote-2-regla-limite`) y el «Ajustar a S/ X» de los avisos en el PR #1424 (lote 3, rama `encargo/2026-12-10-presupuestos-ia-2-4-lote-3-ia-avisos`). Los dos están en auto-merge. Su ticket con el detalle (qué falta y cómo arreglarlo) es `tickets/done/budget-tied-to-income-or-expense.md`, secciones «Pendiente: el canal del Modo Nube» y «Residual: la marca «≈»…», y la descripción del PR #1424, sección «Qué quedó fuera».
- `git fetch` y mira si `origin/2.4` ya trae `Yala/App/Logic/LimiteDelPresupuesto/`. Si lo trae, parte de `origin/2.4` y sigue.
- Si no lo trae, **no esperes**: crea tu worktree sobre la rama del #1423 (y trae con `git merge` la del #1424 si aún no entró) y sigue. Antes de abrir tu PR, rebasa **una sola vez** sobre `origin/2.4`: los commits de esos PR que ya entraron se saltan como «previously applied». Si alguno no entró para entonces, deja tu PR contra `2.4` igual, anota en el cierre cuáles commits ajenos lleva debajo y por qué, y no esperes su merge ni su CI.

## Decisión citada
Jürgen, 2026-12-10, t2340u-3: «Si» al lote chico de presupuestos que cablea la regla del límite al Modo Nube y resuelve los detalles con lo recomendado. Por eso:

1. **La regla viaja por el Modo Nube.** Hoy `limitRule` y `limitRulePercent` solo viajan por iCloud: con la cuenta en la nube, la regla se queda en el teléfono que la eligió y los demás ven el monto escrito. Tras este lote, dos teléfonos con la misma cuenta en la nube calculan el mismo límite.
2. **«≈» (recomendado, sin debate):** cuando el límite por regla sale de una tasa aproximada, la marca «≈» aparece en los cuatro sitios que quedaron sin ella, cada uno con el arreglo propuesto en el ticket:
   - el «de S/ Y» de la línea gris «S/ X de S/ Y» (`BudgetSpentLine`, en `BudgetRemainingViews.swift`): un `limitIsEstimate` en esa vista, pasado desde la fila y desde el Panel;
   - la tarjeta y las filas del Panel (`BudgetWidgetRow`, `BudgetsWidget`): llevar al Panel las magnitudes de lo gastado y usar `rowApproximateMarks`, el mismo criterio que la fila de Planificación (no inventes un tercer criterio);
   - las gráficas del presupuesto (`BudgetChartsView`): `summary.limitIsApproximate` en el límite de la tarjeta, en la anotación de su línea y en la etiqueta de VoiceOver;
   - la predicción «cómo cierra el mes» (`PrediccionGastoVistas.swift`): llevar a `PrediccionGastoFrase` las magnitudes de lo gastado y del límite y marcar sobre |diferencia| («te pasarás por X», «para llegar, X por día»).
3. **Meses pasados en la gráfica (recomendado):** cada mes pasado se pinta con **su propio límite**, el que la regla da para ese mes (se deriva, no se guarda), y no con el límite de hoy; con «≈» si el límite de ese mes sale de una tasa aproximada. Un presupuesto de monto fijo no cambia. Hoy el historial puede pintar los meses pasados con el límite de hoy (lo dice el PR #1424): comprueba qué hace el código tras el rebase y, si sigue así, corrígelo en `BudgetsViewModel.getHistoricalSpending` (la rama del #1423 ya llama a `LimiteDelPresupuesto.delPeriodo(budget, intervalo:)` por período).
4. **«Ajustar a S/ X» desde el aviso (recomendado):** el botón de la notificación abre **directo el editor** del presupuesto con el monto ya escrito (entrada `prefill` de `BudgetEditorView`, que acepta monto y regla), en vez del presupuesto con «Ajustar a S/ X» arriba. Nada cambia hasta que la persona toque Guardar. Son unas 4 líneas en `Yala/Services/NotificationService.swift` y, si hace falta, un parámetro en `BudgetDetailView.swift`. Si el aviso no trae los datos para el editor, cae al comportamiento de hoy (abre el presupuesto): nunca una pantalla vacía.

## Qué construir
- **Modo Nube**, con el molde del commit `a0537099be` (el logo del catálogo, `brand_logo_id`, v14): `budgets.limit_rule` (text) y `budgets.limit_rule_percent` (numeric) en `capability_manifest.json` con su `"since"` y la subida de la versión del manifiesto (`SyncCapability.clientManifestVersion`, hoy 14 en `origin/2.4`: mira la que haya al rebasar y toma la siguiente libre, sin pisar otra), `EntityEmissionMap`, `EntityApplyMap`, `DeltaEmitter`, `CloudSyncEngine`, `AccountLinkReemit` (reemisión al subir de versión), `supabase-staging.ddl`, la migración nueva en `qa/cloud/` (`g42_01_budget_limit_rule.sql` con su rollback y su `-remote.sh`; si `g42_01` ya existe, el siguiente libre), `docs/RUNBOOK-staging-ddl.md` y `qa/cloud/README.md`, con sus pruebas (`AccountLineSyncTests`, `gateway/test/config.test.ts`, `gateway/test/manifest.capability.test.ts` y una carpeta nueva `YalaTests/PresupuestosIALimiteNube/`: una regla elegida en un teléfono llega al otro con la misma cifra; un presupuesto de antes llega como «fijo»; una versión vieja del cliente no rompe). Las columnas nuevas tienen valor por defecto: nada se borra ni cambia de tipo.
- **«≈» y meses pasados:** los puntos 2 y 3, con sus pruebas en `YalaTests/PresupuestosIALimiteNube/` y un caso de interfaz en `YalaUITests/PresupuestosIALimiteNube/` (límite por regla con tasa aproximada: la fila, el Panel y la gráfica dicen «≈»).
- **Ajustar:** el punto 4, con prueba del destino al tocar la notificación (sin el aviso real: el destino se prueba con la entrada de la notificación inyectada).
- Textos nuevos, si hacen falta, en `PresupuestosIALimiteNube.strings` (16 idiomas, `es-419` neutro) con `L10n+PresupuestosIALimiteNube.swift`. No toques `Localizable.strings` ni `project.pbxproj`.
- El ticket `tickets/done/budget-tied-to-income-or-expense.md`: quita lo «Pendiente» y lo «Residual» que este lote resuelve y deja anotado lo que no.

## Qué NO hay que tocar
- Ni las reglas de avisos ni las sugerencias de la IA del lote 3, ni la predicción salvo la marca «≈» de sus restas, ni el gateway de IA.
- `FinancialScoreAlertsLogic.overBudgets` (todavía compara contra `limitAmount`) y las lecturas de `limitAmount` de Grupos, asistentes, semillas, onboarding y chat guiado: están fuera de este lote. Si lo ves, déjalo escrito como hallazgo en el cierre con su card, sin arreglarlo.
- Nunca borres ni cambies de tipo un campo que ya está en producción.
- **Ningún despliegue.** CloudKit, Supabase (la migración de `qa/cloud/`), Worker y gateway los despliega solo Dan. Tú dejas el cambio escrito en el repo y lo listas en el cierre bajo «Para Dan», con orden de despliegue (DDL, Worker y después la app) y cómo se comprueba. No apliques la migración en ningún servidor.
- Nada de esperar a otro PR: partes de lo que haya, rebasas una sola vez sobre `origin/2.4` y abres tu PR; no esperes el CI ni el merge de ningún otro.
- Dinero y fechas: el mes es un intervalo que cierra en 23:59:59 (`-1s` de `CLAUDE.md`); una cifra que sale por la regla y la que muestra la pantalla salen de la misma función.
- Solo con datos inventados: nada real en capturas ni en pruebas.

## Cómo se sabe que está bien
- Con la cuenta en la nube, la regla («según lo que ganas» o «según lo que gastas») y su porcentaje llegan al segundo teléfono y el límite sale igual; un presupuesto de antes sigue en «fijo»; con iCloud nada cambia.
- Un límite por regla con tasa aproximada lleva «≈» en la línea gris, en la tarjeta y las filas del Panel, en las gráficas y en la predicción; con tasa exacta no sale ninguna (cada prueba nueva con su mutante en rojo).
- Los meses pasados de la gráfica usan su propio límite.
- Tocar «Ajustar a S/ X» abre el editor con el monto escrito y no guarda nada solo.
- Paridad del manifiesto y del esquema verdes (`gateway` con `npm test`), `coverage-index` local al día.
- Capturas en `capturas/2026-12-10-presupuestos-ia-lote-4/` (claro, oscuro y AX5) de la fila, el Panel, la gráfica y el editor abierto desde el aviso.
- Device-QA: simulador con Yala Dev y staging para lo del Modo Nube; en el iPhone 14 (cuenta REAL de Jürgen) solo un presupuesto `PRUEBA-…`, borrado antes de cerrar y listado en el cierre. No cambies el límite de ningún presupuesto real y no actives ni cambies la nube en el iPhone 14.
- Corre `YalaTests` entera una sola vez al final. Si cualquier prueba pide archivos fuera del `toca:`, `BLOQUEANTE:` con el archivo.
- En el cierre, bajo «Para Dan»: la migración de `qa/cloud/`, el manifiesto, el orden de despliegue y la comprobación; y que el esquema de iCloud de `CD_limitRule` y `CD_limitRulePercent` en Production (pendiente de Dan desde el lote 2) sigue frenando la subida a TestFlight mientras esté en `pendingProductionDeploy`.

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

## Paso 0 — decisiones (resueltas en autónomo, bypass; Frank, 2026-12-10)

Nadie contestó durante la sesión, así que en cada nodo se tomó la opción recomendada. Se pueden discutir en el PR.

1. **Cómo viaja la regla por la nube.** Dos columnas nuevas, `budgets.limit_rule` y `budgets.limit_rule_percent`, con `safe` y `since: 15`, sin `group_key`; el manifiesto pasa a la v15. En el servidor, NULL equivale a «fijo» y a 0, así que un presupuesto de antes llega como fijo y el Merkle de las filas viejas cuadra. La migración es la `g44_01`, porque la `g42_01` ya estaba ocupada.
2. **Qué sube al pasar a la v15.** El apunte es por columna, como el ciclo de la tarjeta de la v5: se reemite lo apuntado y las columnas con valor cuya unidad no tiene reloj. Nunca se reemite «todo lo que tenga valor».
3. **«≈» en la gráfica.** Un presupuesto de monto fijo conserva su línea de siempre. Con regla, cada mes tiene su propio límite: va como marca sobre su barra y lleva «≈» si es aproximado. La raya de cada barra solo sale si los límites de los meses no son todos iguales.
4. **«Ajustar a S/ X» desde el aviso.** Abre el detalle del presupuesto y, encima, el editor ya relleno con el monto y la regla «fijo». No guarda nada por su cuenta. Si el aviso llega sin datos o ya no está vigente, el detalle se queda como al tocar el aviso. La vigencia se mide contra el monto fijo, igual que el productor del aviso (lote 3). Los presupuestos con regla quedan anotados como hallazgo.
5. **Panel.** Se toca `PanelWidgetSection.swift`, que está fuera del `toca:`, para pasarle las magnitudes al widget: es una línea.
6. **Fuera de este lote.** Quedan sin «≈» dos sitios: «Para llegar, unos S/ X por día» y `CashFlowDetailLineRow`. Los dos están anotados en el ticket.
7. **Pruebas y evidencia.**
   - La siembra de interfaz simula el aviso con `EditorDesdeElAviso.shared.pedir`.
   - El «antes» es una reconstrucción con mutantes, no un build de la base.
   - AX5 corre solo para las capturas, porque es inestable como red.
   - El gate se lanza con `-derivedDataPath` de la sesión y `-jobs 2`.
