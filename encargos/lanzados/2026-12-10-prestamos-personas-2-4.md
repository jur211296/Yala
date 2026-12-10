Yala
# Préstamos con personas 2.4: «Le presté / Me prestó» en la ficha de la persona, con abonos y saldo por persona
---
toca: Yala/App/Views/Compartido/, Yala/Models/SplitExpense.swift, Yala/Models/SplitSettlement.swift, Yala/App/Logic/GroupBridgeStatsAdjustment.swift, Yala/App/Logic/Prestamos/, Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/Services/Groups/GroupSettlementReminderService.swift, Yala/Services/Groups/GroupExpenseService.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/Resources/*.lproj/Localizable.strings, qa/cloud/prestamos_2_4_*, YalaTests/Prestamos/, YalaUITests/Prestamos/, capturas/2026-12-09-prestamos-personas-2-4/, tickets/backlog/2026-12-07-maquetas-prestamos-personas-2-4.md, tickets/done/2026-12-07-maquetas-prestamos-personas-2-4.md, tickets/backlog/debt-tracking.md, tickets/discarded/debt-tracking.md
esfuerzo: high
cierre: cierra-sola
card: tablero-seguimiento-de-deudas-personales-xjgs
---

Construcción de 2.4 (un PR). Jürgen eligió el 2026-12-09 (t2332u, «El préstamo de personas lo veo bien con lo recomendado») **todo lo recomendado** en las maquetas de préstamos con personas: **A1** («Le presté / Me prestó» en la ficha de la persona), fecha opcional con recordatorio suave solo para quien prestó, lo prestado «por cobrar» dentro del saldo, y **gratis y sin límite** (nada Pro; Jürgen 2026-12-09, t2329u: cuotas, préstamos y metas son todo free).

Card: `tablero-seguimiento-de-deudas-personales-xjgs`. Enlaza el PR.

## Qué construir
El ticket `tickets/backlog/2026-12-07-maquetas-prestamos-personas-2-4.md` (en `origin/2.4`) ya describe exactamente la recomendación: «Qué cambia para la persona», «Qué se toca», los 10 criterios de aceptación y las pruebas previstas. **Constrúyelo tal cual.** Maquetas: https://claude.ai/artifact/5j37Q8VbiNqQRNsnKhBz3P (fuente `docs/propuestas/prestamos-personas-2-4/index.html`, PR #1388). Quita del ticket «Espera la elección de Jürgen» y anota la decisión citada abajo. Pasa `tickets/backlog/debt-tracking.md` a `tickets/discarded/` con una línea que diga que lo sustituye este ticket.

## Ajustes al ticket
- **Columna nueva en el servidor de Grupos (marca de préstamo y fecha acordada):** no la despliegues. Déjala escrita en `qa/cloud/prestamos_2_4_*.sql` con su rollback y su script de aplicación, igual que `qa/cloud/g42_01_*`, y descríbela en el cierre para Dan (Jürgen ya autorizó que Dan despliegue lo necesario). **La app tiene que ser compatible con el servidor sin la columna:** si el servidor no la tiene, el préstamo funciona en el teléfono y se sincroniza como un gasto normal sin perder nada, y nada se rompe para quien tenga una versión anterior. Con eso el PR puede entrar en auto-merge como siempre; el criterio 9 (verlo en otro dispositivo y al revés en Diego) queda pendiente del despliegue y su ticket hijo pasa a blocked con su card.
- **Avisos:** el recordatorio usa el nivel «Te conviene saber» de los avisos de 2.4. Si la sesión de notificaciones que ya existe cambió esos nombres en `origin/2.4`, usa lo que haya; no toques los archivos de notificaciones fuera del `toca:` (si hace falta, `BLOQUEANTE:`).
- **Grupo de dos oculto:** reusa el que ya existe por persona; no crees grupos visibles ni nada en «Compartido» que la persona no haya pedido.
- Si necesitas un archivo de modelo o de sync fuera del `toca:`, avisa con `BLOQUEANTE:` y di cuál.

## Qué NO hay que tocar
- Ningún despliegue (CloudKit, Supabase, Worker, gateway, SQL): eso lo hace Dan.
- Préstamos de banco con cuotas y TEA: son de la card de Cuotas, no de aquí.
- Sin intereses ni Pro.

## Cómo se sabe que está bien
- Los 10 criterios de aceptación del ticket (el 9, según lo de arriba), con pruebas unit en `YalaTests/Prestamos/` (cada prueba nueva con su mutante en rojo) y XCUITest en `YalaUITests/Prestamos/` con datos sembrados por argumento `-uitest-*`.
- Revisión de lógica cara: toca sync, cálculos de dinero y avisos, así que pasa por el paso 4 bis de `/gate`.
- Capturas en `capturas/2026-12-09-prestamos-personas-2-4/`: botones en la ficha, alta «Le presté» y «Me prestó», desglose del saldo, marca en la tarjeta de Personas, abono parcial y total, Flujo de caja, aviso en Bandeja, imagen para WhatsApp; claro, oscuro y AX5, junto a la maqueta.
- Device-QA: en el simulador con Yala Dev todo lo que se pueda; en el iPhone 14 solo lo que no rompa las reglas de abajo (nada en Compartido ni en grupos en la cuenta real: los préstamos viven en Compartido, así que en el iPhone 14 se prueba solo con Yala Dev y la cuenta de staging, nunca en el TestFlight real).
- El ticket pasa de `tickets/backlog/` a `tickets/done/` al cerrar, con la card enlazada.
- Corre `YalaTests` entera una sola vez al final.

## Decisión citada
Jürgen, 2026-12-09, t2332u: «El préstamo de personas lo veo bien con lo recomendado. Y que Dan despliegue todo lo necesario». Y t2329u: «cuotas y ahorros es todo free, nada pro».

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
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices; no conectes ni desconectes integraciones reales; ningún pago real . Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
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

## Paso 0 — decisiones (resueltas en autónomo, bypass, 2026-12-10 01:35 Lima)

Ficheros (nota, no pregunta): `Yala/Models/SplitSettlement.swift` · `Yala/App/Logic/Prestamos/PrestamosLogic.swift` (nuevo) ·
`Yala/Services/Groups/GroupExpenseService.swift` · `Yala/Services/Groups/GroupSettlementReminderService.swift` ·
`Yala/App/Views/Compartido/` (ficha, tarjeta, hojas nuevas de alta, abono e imagen) · `Yala/App/ViewModels/CashFlowPlanViewModel.swift` ·
`Yala/Resources/*.lproj/Localizable.strings` · `qa/cloud/prestamos_2_4_*` · `YalaTests/Prestamos/` · `YalaUITests/Prestamos/` · tickets del `toca:`.

1. **Qué es un préstamo en el modelo → un `SplitSettlement` marcado, no un `SplitExpense`.** El ticket decía gasto con toda
   la parte en el deudor. Medido en `GroupTransactionBridge.bridgeExpense`: «Me prestó» como gasto cae en el Caso B y crea una
   pata `-500` clasificable como GASTO en «Grupos», y no mueve la cuenta real: incumple los criterios 1 y 5, y arreglarlo pide
   tocar `GroupTransactionBridge.swift`, fuera del `toca:`. Como pago, el puente ya hace lo correcto en los dos sentidos
   (Caso C: cuenta −500 y «Grupos» +500; Caso D al revés), con subcategorías de liquidación que no son gasto ni ingreso. El
   saldo con la persona sale igual (te debe 500). Y es más compatible: una app vieja de Diego lee «Jürgen te pagó 500» (te debe
   500), no un gasto suyo de 500.
2. **Marca y fecha: campos solo de este dispositivo** (`isLoan`, `loanDueDate`, `loanRemindMe`), molde `bridgePending`, sin
   emisión. El servidor sin columna recibe un pago normal: nada se pierde ni se rompe. El cableado al wire (manifest v6,
   `columnSince`, emisor, apply, DDL, tests del gateway) queda en un ticket hijo `blocked` hasta que Dan despliegue el SQL de
   `qa/cloud/prestamos_2_4_*`. Precio aceptado mientras tanto: en otro dispositivo el préstamo se ve como un pago, sin la marca.
3. **Abonos**: un pago normal en sentido contrario. Se aplican primero a los préstamos, del más viejo al más nuevo, y lo que
   sobre va al resto («Sin grupo»). Determinista en todos los dispositivos; cuadra con la maqueta (150 → préstamo; 350 + 42,50).
4. **Aviso**: nivel «Te conviene saber». No hay un `TipoAviso24` propio de préstamos y crearlo es `TipoAviso24.swift`, fuera
   del `toca:` (BLOQUEANTE menor, se anota). Se usa `.grupoTePagaron` (nivel `.saber`) para la Bandeja y una notificación de
   calendario a las 9:00 programada por el servicio de recordatorios.
5. **Flujo de caja**: el cálculo de lo que devuelve cada persona va en `PrestamosLogic` y el ViewModel lo expone; si pintarlo
   exige una vista de Planificación fuera del `toca:`, se anota como BLOQUEANTE con el fichero.
6. **Sin intereses, sin Pro, sin límite**, como decidió Jürgen (t2332u, t2329u).
