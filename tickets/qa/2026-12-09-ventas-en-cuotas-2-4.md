---
id: 2026-12-09-ventas-en-cuotas-2-4
status: qa
priority: medium
area: planning
created: 2026-12-10
updated: 2026-12-11
source: Idea de Jürgen (9-dic-2026, «podría en cuotas haber ventas en cuotas, por ejemplo si le vendo a alguien un iPhone en cuotas, y combinarlo con lo de préstamos con personas quizá pero no obligatorio»). Eligió la opción C («entra en 2.4»). Diseño en docs/propuestas/ventas-en-cuotas-2-4/. Card tablero-ventas-en-cuotas-lo-que-te-pagan-en-cuot-nbvk
depends_on: lote P04 (Cuotas) y lote P05 (Préstamos con personas, A1)
---
# Ventas en cuotas (2.4)

**Decidido por Jürgen el 10-dic-2026: «Elijo C2 + A+A+A+A»** (decisión `t2340u-2`; maquetas en el artifact
https://claude.ai/artifact/8UwWtUAt1yixkSgA8CKBLC, fuente `docs/propuestas/ventas-en-cuotas-2-4/index.html`):

| Pregunta | Elegido |
|---|---|
| Cómo se distingue una venta de una compra en Cuotas | **C2**: segmento «Compras · Ventas» arriba de Cuotas; «Compras» es P04 sin cambios |
| ¿La venta cuenta como ingreso? | **A**: cada venta elige, por defecto «Ingreso»; la otra es «Me están devolviendo» |
| ¿Cuándo cuenta el ingreso? | **A**: cada cuota, cuando la cobras |
| Enlace con la persona | **A**: se elige en el alta (opcional) y la ficha la lee; ni grupo de dos ni préstamo |
| Recordatorio | **A**: aviso a las 9:00 del día de la cuota, «Te conviene saber», solo a quien vende |

Todo gratis, sin candados (Jürgen, 9-dic). Construido el 11-dic-2026 sobre P04 y P05 ya en `2.4`.

## Qué cambia para la persona

- **Alta.** En los dos segmentos, «＋ Compra o venta en cuotas» abre el formulario con «Compré | Vendí» arriba (en
  Ventas, ya en «Vendí»). «Vendí»
  pide qué vendiste, precio, número de cuotas, primera cuota, cuenta donde se cobra, «¿A quién?» opcional (entre tus
  Personas), «Cuenta como: Ingreso | Me están devolviendo» (marcado «Ingreso») y «Avisarme el día de cada cuota».
  La cuota se calcula sin intereses; la última absorbe el residuo de céntimos.
- **Lista de Cuotas.** Arriba, el segmento «Compras · pagas | Ventas · te pagan». «Compras» es la pantalla de P04 con
  su «Pagas en dic». «Ventas» tiene su propio hero, «Te pagan en dic» (en verde, «incluye S/ 380.00 atrasados» y «te
  falta cobrar…»), y debajo las secciones «Por cobrar» y «Cobradas». Cada venta dice «3 de 6 · 15 dic · faltan
  S/ 1,200.00» con su barra de lo cobrado. Sin ventas, el segmento enseña su vacío con «Venta en cuotas».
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

- Modelo: la venta vive en `ScheduledPayment` con cinco campos opcionales (`saleTotal`, `saleInstallmentCount`,
  `saleFirstDueDate`, `saleCountsAs`, `salePersonZoneID`); lo cobrado se suma de los registros enlazados. Migración
  ligera de SwiftData; iCloud (los dos `.ckdb` de desarrollo y `pendingProductionDeploy`) y la nube en la v18
  (`SyncCapability.ventasCuotasSince`, `EntityEmissionMap`, `EntityApplyMap`, reemisión al subir). Las columnas del
  servidor (`qa/cloud/ventas_cuotas_2_4_*`) las despliega Dan: DDL → Worker → app.
- Cobros: cada cuota crea un pago planificado con `transactionType = "income"` (ya existe en
  `Yala/Models/ScheduledPayment.swift`), enlazado a la venta. El emparejado con la Bandeja es el de hoy (mismo monto,
  ±5 días).
- `Yala/App/Views/Planning/`: segmento «Compras · Ventas» en `CuotasListView`, el segmento Ventas
  (`VentasEnCuotas24/`), alta con «Compré | Vendí», detalle con calendario, hoja de cobro y la sección «Por cobrar ·
  ventas» de Planificados.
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
2. Con las cuotas 1 y 2 cobradas, el segmento Ventas de Cuotas dice «3 de 6 · 15 dic · faltan S/ 1,200.00» y la barra
   está al 33 %.
3. «Cobré» en la cuota 3 sube BCP Soles en S/ 300.00, suma S/ 300.00 a los ingresos de diciembre y deja «faltan
   S/ 900.00».
4. «Una parte» de S/ 150.00 en la cuota 3 deja «150.00 de 300.00» en el calendario, la cuota sigue el 15 dic con
   S/ 150.00 por cobrar y la venta dice «faltan S/ 1,050.00».
5. Una venta de S/ 1,000.00 en 3 cuotas da 333.33, 333.33 y 333.34.
6. Una venta «me están devolviendo» de S/ 900.00 en 5 cuotas (S/ 180.00): cobrar la cuota sube la cuenta en S/ 180.00 y
   los ingresos del mes no cambian.
7. Bicicleta de S/ 1,200.00 en 4 cuotas el día 5, con la 1 cobrada: el 10 dic la cuota 2 dice «Atrasada · 5 días»,
   sigue en Planificados y en el Flujo de caja de diciembre, y no se marca sola.
8. El hero del segmento Ventas, «Te pagan en dic», con iPhone (S/ 300.00), bicicleta (S/ 300.00 atrasada) y celular de Carla (cuota 4 S/ 180.00 más
   S/ 80.00 que faltan de la 3) es S/ 860.00, con «S/ 380.00 atrasados».
9. Diego con préstamo (falta S/ 350.00), gasto sin grupo (S/ 42.50) y la venta (falta S/ 1,200.00): su ficha dice «Te
   debe S/ 1,592.50» y el desglose cuadra al céntimo. Cobrar desde la ficha y desde el segmento Ventas de Cuotas deja el mismo número.
10. El saldo total del Panel no cambia al guardar la venta, con el interruptor de grupos encendido o apagado; «Te deben
    por ventas» muestra S/ 2,540.00 con las tres ventas del ejemplo.
11. Una venta sin persona no aparece en ninguna ficha y todo lo demás funciona igual.
12. Con el recordatorio encendido, el aviso sale el día de la cuota a las 9:00 y no antes; si la cuota ya está cobrada,
    no sale.
13. La última cuota cobrada pasa la venta a «Cobradas» en el segmento Ventas y quita sus cobros de Planificados y del
    Flujo de caja.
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

## Qué quedó fuera (11-dic-2026)

- **«Te deben por ventas» en el Panel no se pinta.** La cifra está calculada y probada (`VentaCuotasLogic.teDebenPorVentas`,
  S/ 2,540.00), pero la línea va en `Yala/App/Views/Panel/HeroMonthView.swift` o `PanelView.swift`, fuera del alcance del
  encargo. El saldo total sí queda fuera por construcción: guardar una venta no crea registros.
- **Flujo de caja:** cada cuota pendiente entra como ingreso en su mes (la atrasada, hoy), sin sublínea por venta ni
  línea «Te devuelven».
- **«Mover fecha» y «Pasar a la última cuota»** no están: lo que falta de una cuota se queda en esa cuota y en su fecha.
- **El aviso** es la notificación de las 9:00. Si la cuota sigue sin cobrar, al volver a Yala queda en Bandeja › Avisos
  (una vez por cuota) y abre Planificación; no lleva «Ya me pagó», «Mandarle recordatorio» ni «Mover fecha». Sin permiso
  de notificaciones no se apunta nada, igual que los préstamos.
- **La preferencia del aviso** es local del teléfono, no viaja.
- **«¿A quién?»** solo ofrece personas con grupo de dos.
- En la ficha, la venta entra en la cifra «Te debe» y en su sección «Ventas en cuotas».

- **Con algo cobrado, la venta solo cambia a otra cuenta de su misma moneda** (revisor del gate): lo cobrado se suma
  en la moneda de la venta.
- **Estadísticas:** si la lectura de las ventas falla, sus cobros en «Me están devolviendo» cuentan como ingreso ese
  cálculo, sin rastro. Es el mismo molde que su hermano de préstamos (`PrestamosEnEstadisticas`); no se tocó.
- **Un cobro parcial fechado de la víspera a dos días después de su cuota** puede hacer que el arranque de la Bandeja
  avance esa cuota sin borrador hasta que una pantalla de ventas reconcilia (ventana de `hasLinkedTransaction`, de antes).

## Probado en el iPhone 14 (11-dic-2026, Yala Dev, almacén de prueba)

Venta `PRUEBA-bici` sin persona (900 en 5 cuotas, la primera hoy): se guarda y sale en «Ventas · te pagan»; la cuota
de hoy deja su borrador en la Bandeja (+$180); «Cobré» la marca cobrada, deja «faltan $720» y **retira el borrador**
(la Bandeja pasa de 3 a 2 pendientes). Borrada con «Borrar todo, también los cobros». Evidencia:
`~/Claude/entregas/Yala-2026-12-11-ventas-en-cuotas-2-4-construir/evidencia/iphone14-0*.png`.

**No probado en ningún aparato: el aviso de las 9:00 y su entrada en Bandeja › Avisos.** La revisión solo corre con el
permiso de avisos concedido, y en modo prueba (`-uitest`) la app no lo pide (Ajustes › Yala Dev no tiene ni la fila de
Notificaciones). Lo cubren `cuotaVencidaQuedaEnLaBandeja` y `cuotaNoVencidaOCobradaNoVaALaBandeja`, con mutante.

## Guion para el iPhone 14 (Jürgen u otra sesión)

Con Yala Dev arrancada normal (no en modo prueba), en una cuenta de staging y con los avisos permitidos:

1. Planificación › Cuotas › «Ventas · te pagan» › «Venta en cuotas».
2. Título `PRUEBA-aviso`, precio 300, 3 cuotas, primera cuota **hoy** (después de las 9:00), sin persona. Guardar.
3. Manda Yala a segundo plano y vuelve a abrirla.
4. Bandeja › Avisos: tiene que salir una entrada de `PRUEBA-aviso` (cuota 1). Tócala: abre Planificación.
5. Vuelve a segundo plano y a primer plano: la entrada **no** se duplica.
6. En la venta, «Cobré». Al día siguiente no debe salir aviso de esa cuota.
7. Borra la venta.
