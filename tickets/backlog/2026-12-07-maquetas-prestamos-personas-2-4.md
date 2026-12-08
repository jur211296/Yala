---
id: 2026-12-07-maquetas-prestamos-personas-2-4
status: backlog
priority: medium
area: groups
created: 2026-12-08
updated: 2026-12-08
source: Pedido de Jürgen (7-dic-2026, sesión 7 de 8 de maquetas 2.4). Diseño en docs/propuestas/prestamos-personas-2-4/. Lote P05 del roadmap 2.4. Card tablero-seguimiento-de-deudas-personales-xjgs. Sustituye a tickets/backlog/debt-tracking.md
---
# Préstamos con personas (2.4)

**Espera la elección de Jürgen.** Las maquetas están en el artifact
https://claude.ai/artifact/5j37Q8VbiNqQRNsnKhBz3P (fuente: `docs/propuestas/prestamos-personas-2-4/index.html`, capturas de hoy en `img/`). La
elección se guarda en su base, colección `decisiones`, un documento por tema con `opcion`, `nota` y `cuando`:
`propuesta` (A1…C2), `alta`, `fecha`, `saldo` y `pro`.

Este ticket describe la **recomendación: A1**, con fecha opcional y recordatorio suave, el préstamo «por cobrar» dentro
del saldo y gratis. Si Jürgen elige otra cosa, se reescriben las secciones afectadas antes de encolarlo.

## Qué cambia para la persona

- **En la ficha de una persona** (Compartido › Personas › Diego) aparecen «Le presté» y «Me prestó» bajo la fila
  «Nuevo gasto · Voz · Foto · Yala IA». Un préstamo no se confunde con un gasto compartido porque se anota desde su propio botón.
- **«Le presté»** pide monto, cuenta de salida, fecha, nota y, opcional, «¿para cuándo?». Sin intereses.
- **El saldo de la persona suma todo** («Con Diego te deben S/ 392.50») y lo desglosa: «Préstamo del 14 nov
  S/ 350.00 · Sin grupo S/ 42.50», con una barra de cuánto devolvió.
- **En la lista de Personas** la tarjeta lleva la marca «Préstamo» y el resumen.
- **«Registrar abono»** con «Todo» o «Una parte»: el abono es un pago parcial. La fila dice «Abonó S/ 150.00».
- **Fecha opcional.** Si la hay y el recordatorio está encendido, ese día a las 9:00 llega un aviso solo a quien
  prestó, nivel «Te conviene saber» de los avisos de 2.4, y queda en Bandeja › Avisos con «Mandarle recordatorio» y
  «Mover fecha». A la otra persona no le llega nada si no se lo manda uno.
- **«Recordarle»** arma una imagen en tercera persona («Jürgen te prestó S/ 500.00 · Faltan S/ 350.00») para
  mandar por WhatsApp.
- **Saldo y Flujo de caja.** Lo prestado pasa de la cuenta a «por cobrar» y lo que te prestaron queda «por pagar».
  El Panel lo suma con el mismo interruptor de hoy («Incluir grupos en saldo total»), y el Flujo de caja muestra
  «Diego te devuelve S/ 350.00» en su fecha; sin fecha, al final del mes, en gris y fuera del «te queda». Prestar no
  es gasto y que te devuelvan no es ingreso.
- **Gratis y sin límite**, como Compartido.

## Qué se toca

- `Yala/App/Views/Compartido/`: botones de la ficha, alta «Le presté / Me prestó», desglose del hero, marca en la
  tarjeta, hoja de abono, imagen para compartir.
- Modelo: un préstamo es un `SplitExpense` del grupo de dos oculto de la persona, con toda la parte en el deudor y
  una marca nueva de tipo «préstamo», más la fecha acordada opcional. **Columna nueva en el servidor de Grupos:
  despliegue de Dan, antes del merge.** El abono reusa `SplitSettlement` con `PaymentScope.part`.
- Saldo: el bridge ya lleva lo prestado a la cuenta del sistema «Grupos» con «Préstamo a grupos» y «Cobro de
  préstamo» (`GroupBridgeStatsAdjustment`); un préstamo no tiene pata de costo, así que hay que comprobar que no
  entra como gasto ni como ingreso en ninguna calculadora.
- Flujo de caja (`CashFlowPlanViewModel`): líneas de por cobrar y por pagar.
- Recordatorio: `GroupSettlementReminderService` con la fecha acordada, en el lenguaje de avisos de 2.4.
- Copy nuevo en los 16 idiomas (`.claude/rules/l10n.md`).

## Criterios de aceptación

1. «Le presté S/ 500.00» a Diego desde BCP Soles baja BCP en S/ 500.00, sube «por cobrar» en S/ 500.00 y no cambia
   el gasto del mes.
2. Un abono de S/ 150.00 deja «Te debe S/ 350.00», la barra al 30 % y sube BCP sin contar como ingreso.
3. Con un gasto «sin grupo» de S/ 42.50 con Diego, su tarjeta dice «Te debe S/ 392.50» y el desglose cuadra al céntimo.
4. «Todo» en el abono deja a Diego a mano y el préstamo pasa a liquidadas.
5. «Me prestó» invierte los signos: «Le debes» y «por pagar».
6. Con fecha y recordatorio, el aviso sale el día acordado a las 9:00 y no antes; sin fecha, no sale nada.
7. El Flujo de caja muestra el préstamo en su fecha y lo quita al saldarse.
8. Apagar «Incluir grupos en saldo total» saca también los préstamos del saldo del Panel.
9. El préstamo viaja a un segundo dispositivo y, si Diego tiene Yala y aceptó la invitación, él lo ve al revés.
10. Fechas: un préstamo del día 1 a medianoche no cuenta en dos meses (`CLAUDE.md`, «Cálculos con fechas»).

## Pruebas previstas

- Unit: saldo por persona con préstamo y gasto, abono parcial y total, signos de «me prestó», exclusión de gastos e
  ingresos en estadísticas, líneas del Flujo de caja.
- XCUITest: anotar un préstamo desde la ficha, registrar un abono parcial y ver el desglose.
- Revisión de lógica cara: toca sync, cálculos financieros y notificaciones, así que pasa por el paso 4 bis de `/gate`.
- Device-QA en el iPhone 14 con Yala Dev: el recordatorio del día acordado y el préstamo visto desde la otra persona.
