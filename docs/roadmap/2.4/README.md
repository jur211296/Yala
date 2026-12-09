# Roadmap de Yala 2.3.1 y 2.4

Orden decidido con Jürgen el 2026-12-02, en tres rondas de preguntas, con su GO al final.
Artifact con la ruta y las rondas: https://claude.ai/artifact/HZcS86Vkpsp9BvwfnaSGMg

**Nada se encola por este documento.** El orden de la cola lo da Jürgen y lo aplica Frank cuando él lo pida.
Cada lote tiene su card paraguas en el tablero («Lote Lxx · …», con las cards que cubre y su `toca:`); los lotes
de una sola card, o con encargo ya escrito, llevan el lote y el `toca:` en un comentario de su card.

## El criterio

1. **2.3.1 sale primero** (decisión de Jürgen): Fluidez, Solo gastos, el primer uso, la Bandeja, Dividir una boleta
   y Legal. Se integra en una rama `2.3.1` nueva desde el tag `v2.3` y se mergea a `2.4` al publicar.
   No se sube hasta que Apple apruebe 2.3.
2. **2.4 se ordena por gravedad, valor y dificultad de prueba** (palabras de Jürgen: «más graves, más valor añadido,
   las más difíciles de probar o más largas primero, para tener más tiempo de identificar errores y problemas»).
   Primero lo que duplica o pierde dinero o datos; después lo largo o lo que solo se prueba en el iPhone; luego el
   valor medio. Infra y pulido corren en paralelo en la otra máquina (una sesión de Yala por máquina).
3. **Las tareas chicas van de 3 a 5 por sesión**: un lote, un PR, un cierre.
4. **Barrido de QA, TestFlight y capturas van al final de cada versión**, como ya estaba decidido.
5. **Prioridad de cada card** = la más alta entre la que tenía y la de su bloque (2.3.1 y Graves: alta; Más valor:
   media; Valor medio e Infra: baja). Nada bajó de prioridad; las cards de Jürgen conservan la suya.

## Decisiones de las rondas

| Ronda | Decisión |
|---|---|
| 1 | Los lotes L01 a L10 y L17 van a 2.3.1 con prioridad; 2.4 por gravedad, valor y dificultad de prueba |
| 2 | Rama `2.3.1` desde `v2.3` · Fluidez: opción B (sin la fila de botones bajo el hero, flotante siempre visible) · El Panel de ~20 s en el esqueleto entra en Fluidez; borrar miles e importar 10.000 filas, a 2.4 · La Bandeja con IA usa un histórico de comercios compartido y anónimo (solo comercio y categoría), con su cambio de política en 2.3.1 · Las cards de nube y Grupos deducidas del código y nunca reproducidas pasan a 2.5 · En 2.4 entran Mes según tu día de pago, Cuotas y Préstamos con personas, además de Tutoriales y Conciliador · Conectar Gmail y Outlook pasa a 2.5 (Gmail exige la auditoría CASA, que no se paga) · Notificaciones desde cero se queda en 2.4 |
| 3 | En 2.4 entran Ahorros con metas, Hero que eliges tú, Presupuestos y avisos con IA y Animaciones fluidas; Perfil Empresa y Personal, Resumen del mes y Siri pasan a 2.5 · «Volver a Pro»: opción A, con el precio y sin prueba · Ofertas de Pro: Jürgen se inclina por lo nuestro (StoreKit 2 y gateway), pero antes hay una prueba comparativa con RevenueCat (card propia) y gana lo que dé más beneficios y capacidades · GO al orden |

## El orden

### 2.3.1 · prioridad

| # | Lote | Qué | Cards | Esf. | toca |
|---|---|---|---:|:-:|---|
| 1 | L00 | Ramas 2.3.1 y 2.4 con CI y ruleset — Antes del primer lote de 2.3.1. | 1 | S | .github/workflows/qa.yml, docs/FLUJO-RAMAS-Y-HOTFIX.md, CLAUDE.md (sección de ramas) |
| 2 | L07 | Primer uso sin tropiezos — Bugs que ve todo usuario nuevo. | 5 | M | Yala/App/Views/Transactions/AccountSelectorSheet.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Groups/GroupExpenseFormView.swift, Yala/App/Views/Onboarding/, Yala/Services/Groups/GroupsOnlySignUpPreferenceReset.swift, Yala/App/ContentView.swift |
| 3 | L01 | Fluidez del Panel y del scroll — Opción B: sin fila de botones, flotante fijo. Suma el Panel de ~20 s. | 2 | L | Yala/App/Views/Panel/, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/Views/Statistics/, Yala/App/Views/Records/ |
| 4 | L10 | Bandeja: capa de IA liviana — Con histórico de comercios anónimo y su política (ronda 2). | 4 | L | Yala/App/Logic/BandejaPlanificadoMatchLogic.swift, Yala/App/Logic/InboxMatchLogic.swift, Yala/Services/BankEmail/, Yala/App/Intents/ApplePayPendingStore.swift, gateway/src/, Yala/App/Views/Settings/ (política), Web/src/ (política) |
| 5 | L09 | Bandeja: emparejar y sugerir — Pedidos tuyos del 1 y 2-dic. | 4 | M | Yala/App/Logic/BandejaPlanificadoMatchLogic.swift, Yala/App/Views/Inbox/, Yala/Services/DraftService.swift |
| 6 | L02 | Solo gastos · A: cuentas sin saldos — Lista. | 1 | S | según su encargo (docs/analisis/auditoria-solo-gastos-2-4/informe.md) |
| 7 | L03 | Solo gastos · B+C: Estadísticas — Lista, una sesión. | 2 | M | según su encargo (docs/analisis/auditoria-solo-gastos-2-4/informe.md) |
| 8 | L04 | Solo gastos · D: widget, IA, Grupos, Exportar — Lista. | 1 | M | según su encargo (docs/analisis/auditoria-solo-gastos-2-4/informe.md) |
| 9 | L05 | Solo gastos · E: pulido — Lista. | 1 | S | según su encargo (docs/analisis/auditoria-solo-gastos-2-4/informe.md) |
| 10 | L08 | Dividir una boleta y Compartido — Rótulo «Entre los que participan» ya decidido. | 5 | S | Yala/App/Views/DividirBoleta/, Yala/Services/Groups/DebtSimplificationService.swift, Yala/App/Views/Groups/GroupMemberRow.swift |
| 11 | L17 | Legal en nl, pl, ja y zh — Tras la aprobación de 2.3. | 4 | S | Yala/Utils/AppConstants.swift, Web/src/i18n/, Web/src/ (páginas legales) |
| 12 | L06 | CI: cuarentena y medición del 8-dic — Tiene fecha: 8-dic. | 2 | S | qa/, .github/workflows/, docs/ci-macos-propuesta/ |

### 2.4 · 1. Graves: dinero y datos

| # | Lote | Qué | Cards | Esf. | toca |
|---|---|---|---:|:-:|---|
| 13 | L24a | Grupos: dinero que se duplica o se pierde — Multidispositivo: difícil de probar. | 7 | L | Yala/Services/Groups/GroupTransactionBridge.swift, Yala/Services/Groups/GroupBalanceService.swift, Yala/Services/CloudSync/GroupsAccountAssociation.swift, Yala/App/Views/Settings/GroupsAssociationSection.swift |
| 14 | L22 | Vaciar datos sin duplicar gastos de grupo — Mayoría inferida. | 8 | L | Yala/Utils/DataWipeService.swift, Yala/App/Logic/RemoteWipeCutLogic.swift, Yala/Services/DraftService.swift, Yala/App/Views/Groups/FullModeActivationView.swift |
| 15 | L18 | Tasas de cambio que se corrigen solas | 7 | M | Yala/Services/CurrencyChangeService.swift, Yala/Services/ExchangeRateService.swift, Yala/Services/CurrencyConverter.swift, Yala/Utils/CurrencyUtils.swift, YalaWidgets/ |
| 16 | L23 | Entrar y salir de la cuenta en la nube — Mayoría inferida. | 12 | L | Yala/Services/CloudSync/ (CloudSyncEngine, CloudSyncRuntime, CloudSessionSignOut), gateway/src/ |
| 17 | L21 | Volver a iCloud sin restos — Mayoría inferida, sin reproducir. | 4 | M | Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/MigrationRunner.swift, Yala/Services/CloudSync/MigrationStateMachine.swift |

### 2.4 · 2. Más valor, largas o que se prueban en el iPhone

| # | Lote | Qué | Cards | Esf. | toca |
|---|---|---|---:|:-:|---|
| 18 | L16 | Yala web a producción — Dominio ya elegido: app.yala-app.pe. | 7 | M | Web/, webapp/, gateway/src/, Yala/Services/CloudSync/CloudSessionSignOut.swift, Yala/Models/DraftSourceType.swift |
| 19 | L11 | Live Activity tras Apple Pay — Mide antes si abre con Yala cerrada. | 2 | M | Yala/App/Intents/ (Apple Pay), YalaWidgets/ (Live Activity nueva), Yala/App/Views/Inbox/ |
| 20 | L14 | Notificaciones desde cero — Propuesta visual antes. | 4 | L | Yala/Services/NotificationService.swift, Yala/Services/ReportNotificationService.swift, Yala/Services/ScheduledPaymentNotificationService.swift, Yala/App/Views/Notifications/, Yala/App/Views/Inbox/ |
| 21 | L15 | Live Activities restantes — Depende de L11. | 3 | M | YalaWidgets/ (Live Activities), Yala/Services/BudgetAlertService.swift, Yala/Services/ScheduledPaymentNotificationService.swift, Yala/App/Views/Voice/ |
| 22 | P10 | Tutoriales y guías nuevos — Alta desde el 13-nov. | 5 | L | Yala/App/Views/Onboarding/, Yala/App/Tips/, Yala/App/Models/SetupChecklistManager.swift, Yala/App/Views/Chat/ |
| 23 | P01 | Conciliador de estados de cuenta | 1 | L | Yala/App/Views/Import/, Yala/Services/ImportPreviewService.swift, Yala/App/Views/Accounts/ |
| 24 | P04 | Cuotas y préstamos de banco | 1 | L | Yala/Models/ (modelo nuevo), Yala/App/Views/Planning/, Yala/App/Views/Reports/CashFlow/ |
| 25 | P05 | Préstamos con personas | 1 | L | Yala/App/Views/Compartido/, Yala/Models/ (modelo nuevo) |
| 26 | P06 | Ahorros con metas | 1 | L | Yala/Models/ (modelo nuevo), Yala/App/Views/Planning/, Yala/App/Views/Reports/CashFlow/ |
| 27 | P12 | Presupuestos y avisos con IA | 4 | L | Yala/Models/Budget.swift, Yala/App/Views/Planning/, Yala/App/Views/Reports/CashFlow/, Yala/Services/NotificationService.swift, Yala/Services/InsightsLLMService.swift |
| 28 | L12 | Cuentas: lista y formulario | 3 | L | Yala/App/Views/Settings/AccountsSettingsListView.swift, Yala/App/Views/Accounts/AccountFormView.swift, Yala/App/ViewModels/Accounts/AccountFormViewModel.swift, Yala/Services/AccountCurrencyMigrationService.swift |
| 29 | L13 | Cuentas: análisis y presencia — Propuesta visual antes. | 3 | L | Yala/App/Views/Accounts/AnalisisCuenta/, Yala/App/Views/Panel/Sections/ |

### 2.4 · 3. Valor medio

| # | Lote | Qué | Cards | Esf. | toca |
|---|---|---|---:|:-:|---|
| 30 | L24b | Grupos: invitaciones que se pierden | 5 | M | Yala/Services/Groups/GroupJoinReconciler.swift, Yala/Services/Groups/PendingJoinStore.swift, Yala/Services/Groups/InviteLinkService.swift, Yala/App/Views/Groups/GroupsAccountIsCompleteBlockView.swift, Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift |
| 31 | L19 | Marcas ≈ y cifras que cuadran | 5 | S | Yala/App/Logic/Calculators/, Yala/App/Views/Shared/AmountText.swift, Yala/App/Views/Panel/CashFlowWidget.swift, YalaWidgets/Widgets/ |
| 32 | L20 | Importar y exportar: lo que quedó | 5 | M | Yala/App/Views/Import/, Yala/App/Views/ExportWizard/, Yala/App/Logic/ExportRecordsLogic.swift, Yala/Services/ImportPreviewService.swift |
| 33 | P03 | Mes según tu día de pago | 1 | M | Yala/App/Models/SharedModels.swift (DetailPeriod), Yala/App/Views/Filters/, YalaWidgets/ (WidgetPeriod) |
| 34 | P09 | Grupos: invitar por correo y buscar | 2 | M | Yala/App/Views/Groups/GroupRecordsView.swift, Yala/App/Views/Groups/, gateway/src/ |
| 35 | P15 | Pro: ofertas y «Volver a Pro» — «Volver a Pro»: opción A. Ofertas: primero la comparación con RevenueCat. | 3 | M | Yala/App/Views/Subscription/, Yala/App/Logic/ProPlanStatusLogic.swift, Yala/App/ContentView.swift, gateway/src/ |
| 36 | P08 | Hero que eliges tú | 1 | M | Yala/App/Views/Panel/, Yala/App/Views/Statistics/StatsHeroView.swift |
| 37 | P14 | Animaciones fluidas | 1 | M | Yala/App/Views/Panel/, Yala/App/Views/Shared/ |
| 38 | L30 | Miles de registros sin congelar — Suma 2 cards que no tenían versión. | 3 | M | Yala/App/ViewModels/RecordsViewModel.swift, Yala/Services/TransactionService.swift, Yala/Services/ImportUndoService.swift, Yala/App/Views/Import/ |

### 2.4 · 4. Infra y pulido (otra máquina, en paralelo)

| # | Lote | Qué | Cards | Esf. | toca |
|---|---|---|---:|:-:|---|
| 39 | L25 | CI más rápido y unit lentos | 10 | M | .github/workflows/qa.yml, YalaTests/ (las 8 pruebas lentas nombradas en las cards) |
| 40 | L26 | Pruebas UI estables | 4 | M | YalaUITests/, Yala/Seed/ |
| 41 | L27 | iPad | 6 | M | Yala/App/Views/Shared/ListDetailSplit.swift, Yala/App/Views/Settings/, Yala/App/Views/Reports/, Yala/App/Views/Search/, Yala/App/Views/Records/ |
| 42 | L28 | Texto grande y VoiceOver | 6 | M | Yala/App/Views/Shared/AdaptiveRowStack.swift, Yala/App/Views/Shared/AmountText.swift, Yala/App/Views/Statistics/, Yala/App/Tips/CoachMarkOverlay.swift, Yala/Resources/es-AR.lproj/ |
| 43 | L29 | Textos y formato de cifras — Miles desde 4 cifras: ya decidido. | 5 | S | Yala/Utils/CurrencyFormattingHelper.swift, Yala/Seed/DevSeedDrafts.swift, Yala/App/Views/Reports/CashFlow/CrearPlan/, Yala/Resources/ |
| 44 | T01 | Telemetría y gateway (sin app) — 181 y 182 siguen en QA. | 3 | S | panel/, gateway/src/ |

### Pasan a 2.5

- El reparto de «Vaciar datos» ocupa el almacén de iCloud sin techo y no se retira nunca
- Cuando «Empezar de cero» se para un momento, la cifra del aviso a veces deja fuera los cambios de grupos de otra cuenta
- Al cerrar sesión en la nube, las preferencias que no subieron se pierden sin aviso
- Con el reloj del iPhone atrasado, tus datos dejan de subir a la nube cada hora y Yala te pide volver a iniciar sesión
- Tareas del arranque con una segunda espera pueden leer del almacén tras borrar la cuenta en la nube
- Si el llavero falla al leerse, alguien que nunca tuvo cuenta en la nube no puede cerrar su sesión privada
- Si el teléfono no puede leer sus presupuestos al fusionar cuentas duplicadas, un presupuesto sigue filtrando por una cuenta borrada
- Si falla una lectura mientras se reparan etiquetas o cuentas duplicadas, la reparación puede quedar a medias y dejar etiquetas huérfanas
- Los teléfonos que ya purgaron el historial en la nube no pueden volver a su iCloud
- Si iCloud no termina nunca de importar, entrar en tu cuenta de la nube no se rinde nunca y «Cancelar» no hace nada
- Una referencia que queda colgada durante «Volver a iCloud» no se vuelve a resolver nunca
- Si una invitación interrumpe la bienvenida justo al comprobar Grupos, Ajustes puede quedarse sin responder hasta relanzar
- Conectar Gmail y Outlook con un toque para leer las alertas del banco
- Dos procesos de grupos siguen decidiendo por fila en vez de por grupo cuando hay duplicados antiguos
- El pull de Grupos hace 5 peticiones por cada grupo aunque no haya cambios, y con ~200 grupos chocaría con el límite del Worker
- En Archivados, el aviso de una liquidación que dejé con su importe anterior parece un pago que rechacé
- «Salir de todos mis grupos» cuenta mi segunda fila de miembro como otra persona y clasifica mal el grupo
- Si falla el guardado al preparar tus cambios de grupos, quedan a medio escribir con su copia de seguridad puesta
- Si la nota de hasta dónde bajó cada grupo no se deja leer, la app vuelve a bajar todos los grupos desde cero
- «Transferir y salir» desde Ajustes del grupo no se retoma solo si la app se cierra entre ceder el grupo y salir
- Si soltar la cuenta de grupos falla a medias sin asociación guardada, nunca aparece «Terminar de soltar»
- «Desasociarla y seguir» suelta también la asociación que otro dispositivo sigue usando
- Tras «Empezar desde cero» la app no pregunta si traer los gastos de grupo a tus finanzas
- Perfil Empresa y Personal: separar los gastos del negocio de los de la casa
- Colecciones de cuentas: agrupar cuentas («Casa», «Negocio») para filtrar el Panel por ellas de un toque
- Resumen visual del mes para compartir
- Exportar los insights en un resumen sencillo y fácil de compartir
- Siri AI: integrar Yala con App Intents, Spotlight semántico y skills (cuando salga iOS 27.3)

## Qué quedó fuera de 2.4 y por qué

- **Robustez teórica de nube y Grupos (22 cards → 2.5).** Salen de leer el código y nadie las reprodujo ni las vio
  Sentry. Las que pueden duplicar o perder dinero o datos se quedan en el bloque «Graves».
- **Conectar Gmail y Outlook (→ 2.5).** Gmail con un toque exige la auditoría CASA, que Jürgen decidió no pagar; en
  Perú casi todos usan Gmail y el reenvío ya cubre ese caso.
- **Perfil Empresa y Personal, Resumen del mes y Siri con App Intents (→ 2.5).** Elección de Jürgen en la ronda 3;
  Siri además depende de iOS 27.3.
- **Ya resueltas (→ done con nota):** el plural de «Inicia sesión para subir 1 cambios», el aviso del export en español
  y el token de App Attest que no se olvidaba. Medido en el código de `origin/2.4`.

## Dependencias

- L00 (ramas `2.3.1` y `2.4` con CI en push y ruleset) va antes del primer lote de 2.3.1: hoy `2.3.1` no existe, `qa.yml`
  solo vigila el push de `2.3` y `1.0`, y `2.4` no tiene ruleset.
- Solo gastos va en orden A, B+C, D, E (encargos ya escritos en `~/Claude/entregas/2026-12-02-auditoria-solo-gastos-2-4/encargos/`).
- La Bandeja con IA (L10) reusa lo de L09 y su cambio de política sale con Legal (L17), en 2.3.1.
- Legal (L17) espera a que 2.3 pase a `1.0`.
- Las Live Activities restantes (L15) dependen de la base de Apple Pay (L11); «Aprobar el pago desde la notificación» va con L14.
- Yala web a producción (L16) espera los pasos de consola de Jürgen (Services ID) y los de Dan; se enciende el día que sale 2.4.
- Ofertas de Pro (P15) espera la comparación con RevenueCat.

## Decisiones de Jürgen del 2-dic que este roadmap incorpora

Cada una ya tiene su card en el lote indicado:
emparejar Apple One e iCloud por importe y sugerir en vivo en la Bandeja (L09); capa de IA liviana en correo, Apple Pay
y aviso del banco (L10); medir el flotante frente a la fila de botones (hecho; su decisión, B, va en L01); Solo gastos
aprobado y sin encolar (L02 a L05); fluidez con el Panel primero (L01); rótulo neutro «Entre los que participan» (L08);
build 16 de 2.3 como definitiva, tag `v2.3` y rama `2.4` (punto de partida de este orden).
