---
id: 2026-12-09-ventas-en-cuotas-2-4
status: backlog
priority: medium
area: planning
created: 2026-12-10
updated: 2026-12-10
source: Idea de Jürgen (9-dic-2026, «podría en cuotas haber ventas en cuotas, por ejemplo si le vendo a alguien un iPhone en cuotas, y combinarlo con lo de préstamos con personas quizá pero no obligatorio»). Eligió la opción C («entra en 2.4»). Diseño en docs/propuestas/ventas-en-cuotas-2-4/. Card tablero-ventas-en-cuotas-lo-que-te-pagan-en-cuot-nbvk
depends_on: lote P04 (Cuotas) y lote P05 (Préstamos con personas, A1)
---
# Ventas en cuotas (2.4)

**Espera la elección de Jürgen.** Las maquetas están en el artifact https://claude.ai/artifact/8UwWtUAt1yixkSgA8CKBLC (fuente:
`docs/propuestas/ventas-en-cuotas-2-4/index.html`, capturas de hoy en `img/`). La elección se guarda en su base,
colección `decisiones`, un documento por decisión con `opcion`, `nota` y `cuando`:

| Documento | Pregunta | Opciones (en negrita, la recomendación) |
|---|---|---|
| `propuesta` | Cómo se distingue una venta de una compra en Cuotas | **C1** sección «Te pagan» en la misma lista · C2 segmento «Compras · Ventas» · C3 una lista por fecha con chip |
| `ingreso` | ¿La venta cuenta como ingreso? | **A** cada venta elige, por defecto «ingreso» · B siempre ingreso · C siempre «me están devolviendo» |
| `ingreso_cuando` | ¿Cuándo cuenta el ingreso? | **A** cada cuota, cuando la cobras · B entera el día de la venta |
| `persona` | Enlace con la persona | **A** se elige en el alta y la ficha la lee · B además como préstamo del grupo de dos · C solo un nombre de texto |
| `recordatorio` | Recordatorio de la cuota por cobrar | **A** igual que préstamos · B solo «Recordarle» · C sin recordatorio |

Este ticket describe la **recomendación: C1 + A + A + A + A**. Si Jürgen elige otra cosa, se reescriben las secciones
afectadas antes de encolarlo. Todo gratis, sin candados (Jürgen, 9-dic).

**No se puede construir antes que sus dos dependencias.** Medido en la rama 2.4 el 10-dic: no existen todavía ni la
pantalla de Cuotas (lote P04) ni la ficha con «Le presté» (lote P05). La construcción de Préstamos con personas estaba
en curso en la Mini ese mismo día. Encolar después de los dos.

## Qué cambia para la persona

- **Alta.** En Cuotas, «＋ Compra o venta en cuotas» abre el mismo formulario con «Compré | Vendí» arriba. «Vendí»
  pide qué vendiste, precio, número de cuotas, primera cuota, cuenta donde se cobra, «¿A quién?» opcional (entre tus
  Personas), «Cuenta como: Ingreso | Me están devolviendo» (marcado «Ingreso») y «Avisarme el día de cada cuota».
  La cuota se calcula sin intereses; la última absorbe el residuo de céntimos.
- **Lista de Cuotas.** Arriba, dos números: «Pagas en dic» (cuotas de tarjeta) y «Te pagan en dic» (ventas, en verde,
  con lo atrasado aparte). Debajo, la sección «Te pagan · ventas» y luego las tarjetas como en P04. Cada venta dice
  «3 de 6 · 15 dic · faltan S/ 1,200.00» con su barra de lo cobrado; las cobradas pasan a Terminadas.
- **Detalle.** «Te falta cobrar», el comprador (o «Sin persona · Enlazar»), cómo cuenta, el calendario con el estado
  de cada cuota (cobrada, «100.00 de 180.00», atrasada, por cobrar) y los botones «Cobré», «Una parte» y «Recordarle».
- **Cobro.** «Todo» cobra lo que falta de la cuota; «Una parte» cobra menos, y lo que falta sigue en esa cuota y en
  su fecha (u, opcional, pasa a la última cuota).
- **Atrasada.** Yala no da una cuota por cobrada sola. Pasada su fecha, lleva el chip rojo «Atrasada · N días», se
  queda en el mes de hoy en Planificados y en el Flujo de caja, y ofrece «Ya me pagó», «Una parte» y «Mover fecha».
- **Planificados.** Sección «Por cobrar · ventas» con cada cuota del mes en verde; marcarla aquí es lo mismo que en
  la venta. El hero suma «Te van a pagar +S/ 860.00 por ventas en cuotas».
- **Flujo de caja.** Las cuotas en modo ingreso entran dentro de «Ingresos», una sublínea por venta; las de «me están
  devolviendo», en la línea «Te devuelven». Las dos suman al «te queda» en su mes.
- **Ficha de la persona.** Si la venta tiene persona, su «Te debe» la suma con su desglose («Venta: iPhone 13
  S/ 1,200.00 · Préstamo del 14 nov S/ 350.00 · Sin grupo S/ 42.50») y aparece la sección «Ventas en cuotas». Un cobro
  hecho desde la ficha o desde Cuotas es **el mismo registro**. La otra persona no ve la venta en su Yala.
- **Panel.** Lo que falta cobrar **no entra al saldo total**, ni con «Incluir grupos en saldo total» encendido: no es
  plata que ya tuviste. Va en una línea aparte, «Te deben por ventas».
- **Estadísticas.** Una venta «ingreso» suma a ingresos y a la tasa de ahorro cada cuota en el mes en que se cobra.
  Una «me están devolviendo» nunca suma a ingresos.
- **Recordatorio.** El día de cada cuota, a las 9:00, un aviso solo a quien vende, nivel «Te conviene saber», que queda
  en Bandeja › Avisos con «Ya me pagó», «Mandarle recordatorio» y «Mover fecha». La imagen para WhatsApp va en tercera
  persona («Jürgen te vendió iPhone 13 de 128 GB · Cuota 3 de 6: S/ 300.00 · faltan S/ 1,200.00»).
- **Borrar** una venta a medias pregunta: solo lo que falta (los cobros hechos se quedan como ingresos sueltos) o todo.

## Qué se toca

- Modelo de Cuotas de P04: sentido «compra | venta», modo «ingreso | devolución», persona opcional (referencia al
  grupo persona) y lo cobrado por cuota. Migración ligera de SwiftData; sync por iCloud y por la nube
  (`EntityEmissionMap`, `EntityApplyMap`, espejo CSV). **Si P04 deja el modelo en el servidor, las columnas nuevas son
  despliegue de Dan, antes del merge.**
- Cobros: cada cuota crea un pago planificado con `transactionType = "income"` (ya existe en
  `Yala/Models/ScheduledPayment.swift`), enlazado a la venta. El emparejado con la Bandeja es el de hoy (mismo monto,
  ±5 días).
- `Yala/App/Views/Planning/`: sección, cabecera, alta con «Compré | Vendí», detalle con calendario, hoja de cobro.
- `Yala/App/Views/Compartido/`: línea «Venta» en el desglose de «Te debe» y la sección «Ventas en cuotas» de la ficha.
  El saldo de la persona lee la venta; **no** crea `SplitExpense` ni `SplitSettlement`.
- Cálculos: ingresos y tasa de ahorro (ingreso por cobro; devolución excluida), Panel («Te deben por ventas» fuera del
  saldo total), `CashFlowPlanViewModel` (sublíneas en Ingresos y línea «Te devuelven»).
- Recordatorio: la pieza de préstamos (`GroupSettlementReminderService` en su forma de P05) con la fecha de cada cuota.
- Copy nuevo en los 16 idiomas (`.claude/rules/l10n.md`).

## Criterios de aceptación

Datos: «iPhone 13 de 128 GB» a Diego, S/ 1,800.00 en 6 cuotas, el 15 de cada mes desde el 15 oct 2026, se cobra en
BCP Soles. Hoy, 10 dic 2026.

1. Al guardar, la cuota es S/ 300.00 y se crean 6 cobros planificados de S/ 300.00 del 15 oct al 15 mar.
2. Con las cuotas 1 y 2 cobradas, Cuotas dice «3 de 6 · 15 dic · faltan S/ 1,200.00» y la barra está al 33 %.
3. «Cobré» en la cuota 3 sube BCP Soles en S/ 300.00, suma S/ 300.00 a los ingresos de diciembre y deja «faltan
   S/ 900.00».
4. «Una parte» de S/ 150.00 en la cuota 3 deja «150.00 de 300.00» en el calendario, la cuota sigue el 15 dic con
   S/ 150.00 por cobrar y la venta dice «faltan S/ 1,050.00».
5. Una venta de S/ 1,000.00 en 3 cuotas da 333.33, 333.33 y 333.34.
6. Una venta «me están devolviendo» de S/ 900.00 en 5 cuotas (S/ 180.00): cobrar la cuota sube la cuenta en S/ 180.00 y
   los ingresos del mes no cambian.
7. Bicicleta de S/ 1,200.00 en 4 cuotas el día 5, con la 1 cobrada: el 10 dic la cuota 2 dice «Atrasada · 5 días»,
   sigue en Planificados y en el Flujo de caja de diciembre, y no se marca sola.
8. «Te pagan en dic» con iPhone (S/ 300.00), bicicleta (S/ 300.00 atrasada) y celular de Carla (cuota 4 S/ 180.00 más
   S/ 80.00 que faltan de la 3) es S/ 860.00, con «S/ 380.00 atrasados».
9. Diego con préstamo (falta S/ 350.00), gasto sin grupo (S/ 42.50) y la venta (falta S/ 1,200.00): su ficha dice «Te
   debe S/ 1,592.50» y el desglose cuadra al céntimo. Cobrar desde la ficha y desde Cuotas deja el mismo número.
10. El saldo total del Panel no cambia al guardar la venta, con el interruptor de grupos encendido o apagado; «Te deben
    por ventas» muestra S/ 2,540.00 con las tres ventas del ejemplo.
11. Una venta sin persona no aparece en ninguna ficha y todo lo demás funciona igual.
12. Con el recordatorio encendido, el aviso sale el día de la cuota a las 9:00 y no antes; si la cuota ya está cobrada,
    no sale.
13. La última cuota cobrada pasa la venta a Terminadas y quita sus cobros de Planificados y del Flujo de caja.
14. La venta y sus cobros viajan por iCloud y por la nube a un segundo dispositivo.
15. Fechas: una cuota del día 1 a medianoche no cuenta en dos meses (`CLAUDE.md`, «Cálculos con fechas»).

## Pruebas previstas

- Unit: reparto de cuotas con residuo, estado de cada cuota (cobrada, parcial, atrasada, por cobrar) en el borde de
  medianoche, ingreso por cobro y exclusión de la devolución, «Te pagan en dic» con atrasados, saldo de la persona con
  venta y préstamo, Panel sin la venta en el saldo total.
- XCUITest: anotar una venta con persona desde Cuotas, cobrar una parte y verla en la ficha con el mismo saldo.
- Revisión de lógica cara: toca cálculos financieros, sync, migración y avisos, así que pasa por el paso 4 bis de
  `/gate`.
- Device-QA en el iPhone 14 con Yala Dev: el aviso del día de la cuota y el cobro que llega por la Bandeja.
