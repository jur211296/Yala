Yala
# Lote L19 · Marcas ≈ y cifras que cuadran en Estadísticas, flujo y widget
card: YAL-108
toca: Yala/App/Logic/Calculators/WeekdaySpendingCalculator.swift, Yala/App/Logic/Calculators/TopSpendingCategoriesCalculator.swift, Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/App/Logic/Calculators/CashFlowCalculator.swift, Yala/App/Views/Shared/AmountText.swift, Yala/App/Views/Shared/VariationChip.swift, Yala/App/Views/Panel/CashFlowWidget.swift, Yala/Services/WidgetDataCache.swift, YalaWidgets/Widgets/BalanceWidget.swift, YalaWidgets/Widgets/ExpenseWidget.swift, YalaWidgets/Widgets/CashFlowWidget.swift, YalaWidgets/Widgets/CategoriesPieWidget.swift, YalaTests/MarcasAproximadasL19/, tickets/backlog/weekday-bar-daily-average-unmarked.md, tickets/backlog/fx-category-totals-unmarked.md, tickets/backlog/fx-per-bucket-approximate-signal-missing.md, tickets/backlog/fx-previous-period-amounts-unmarked.md, tickets/backlog/widget-period-balance-ignores-group-bridge-adjustment.md, tickets/done/2026-12-12-lote-l19-marcas-y-cifras.md
cierre: cierra-sola
esfuerzo: high

## Contexto
Lote L19 del roadmap de 2.4 (puesto 31 del orden en docs/roadmap/2.4/README.md), card paraguas YAL-108. Entra en la tanda nocturna del 12-dic, autorizada por Jürgen el 11-dic para que ninguna máquina quede vacía de noche. Son cinco cards chicas del mismo tema: cuando una cifra mezcla monedas y su conversión es aproximada, la app ya marca «≈» en el total del mes y en Resumen, pero en varios lugares secundarios la marca se pierde o la cifra no cuadra con su vecina. La persona ve dos números del mismo gasto y solo uno le dice que es aproximado.

Las cinco cards (cada una con su ticket en tickets/backlog/):
1. YAL-67 · El total de «Gasto promedio por día» (barras por día de la semana) no lleva la marca ≈ que sí lleva en Resumen. Ticket weekday-bar-daily-average-unmarked.md. Pista: WeekdaySpendingCalculator.
2. YAL-69 · Las categorías del desglose no dicen cuál hace aproximado el total del mes. Ticket fx-category-totals-unmarked.md. Pista: TopSpendingCategoriesCalculator, calculateNeedDistribution (InsightsCalculator) y las filas de WidgetDataCache no acumulan la calidad de conversión.
3. YAL-70 · Al tocar un día del gráfico de flujo, el detalle no dice si ese día es aproximado. Ticket fx-per-bucket-approximate-signal-missing.md. Pista: CashFlowData no lleva la señal por tramo; CashFlowCalculator.
4. YAL-71 · El importe del mes anterior con el que comparas nunca dice si es aproximado. Ticket fx-previous-period-amounts-unmarked.md. Pista: CashFlowWidget.previousAmount es un Double suelto, InsightsCalculator no pasa la señal de prevCashFlow y VariationChip no lleva marca.
5. YAL-84 · En el widget, el saldo del período cuenta las patas de préstamo de los gastos de grupo que el gasto del mismo widget excluye. Ticket widget-period-balance-ignores-group-bridge-adjustment.md. Pista: WidgetDataCache.buildPeriodSummary suma con preferredAmount(tx) sin el ajuste ni el filtro de categoría.

Ya existe el patrón de la marca: PieTotalApproximateMark, SideApproximateMark y AmountText (más su prueba AmountTextLogicTests). El commit fcff27b8f0 de origin/2.4 lo aplicó a la tarjeta del presupuesto en Live Activities: úsalo de referencia. Las marcas ≈ de Distribución y Top categorías del lote B de 2.3.1 ya entraron; antes de cada card, mide en origin/2.4 si ya está resuelta. Si lo está, ciérrala con la evidencia y no la rehagas.

Sesiones vecinas: en la otra máquina corren o esperan piezas de Cuotas y del fondo de los formularios (CompraEnCuotas*, Metas24, VentasEnCuotas24, PrestamosHojas, Conciliador). No las toques y no las esperes. Hay un PR abierto de Live Activity de Apple Pay que no toca estos archivos: tampoco lo esperes.

## Qué se pide
1. Para cada card, primero una prueba unitaria en YalaTests/MarcasAproximadasL19/ que falle en origin/2.4 con datos de dos monedas y conversión aproximada (o, para YAL-84, un gasto de grupo con su pata de préstamo). Inyecta fechas y calendario; nada de .now en la lógica probada.
2. Arregla llevando la señal de aproximado por la lógica (calculadoras y WidgetDataCache), no con un parche en la vista. La vista solo muestra la marca con el mismo componente que ya se usa (AmountText o el del widget).
3. YAL-84: el saldo del período del widget usa la misma regla que el gasto del mismo widget (ajuste de grupo y filtro de categoría), para que las dos cifras cuadren.
4. Mutante por card: rompe a propósito el arreglo y confirma que su prueba falla; anótalo en la nota de cierre.
5. Cierra en el tablero las cinco cards con su evidencia (o muévelas con motivo si alguna ya estaba hecha o no se puede), y la paraguas YAL-108 al final. Mueve los cinco tickets de backlog a la nota de cierre tickets/done/2026-12-12-lote-l19-marcas-y-cifras.md, que enlaza la card.

## Qué NO hay que tocar
- El cálculo del total del mes ni de Resumen, que ya marcan bien.
- El diseño de la marca: es la misma ≈ que ya existe; nada de nuevos estilos, colores ni textos. Si alguna card pidiera una decisión de diseño nueva, no la inventes: déjala en «Espera decisión» con 2 o 3 opciones y tu recomendación, y sigue con las demás.
- Textos nuevos: no deberían hacer falta; si alguno resulta imprescindible, va en los 16 idiomas.
- Cuotas, Metas, Ventas en cuotas, Préstamos, Conciliador y Live Activities.
- Si hace falta tocar una vista fuera del toca para pintar la marca, que sea mínima y anotada en «Saltado o asumido sin preguntar».

## Cómo se sabe que está bien
- Cada prueba nueva falla en origin/2.4, pasa con el arreglo y su mutante la hace fallar.
- Con datos de dos monedas en Yala Dev, el promedio por día, las categorías del desglose, el detalle de un día del flujo y el mes anterior de la comparación llevan ≈ cuando corresponde, y no lo llevan con una sola moneda.
- El saldo del período del widget cuadra con su gasto ante un gasto de grupo.
- Siguen verdes AmountTextLogicTests y las pruebas de las calculadoras tocadas.

## Reglas
- Base origin/2.4. Compila una vez (build-for-testing, simulador por su id y -derivedDataPath propio) y corre solo los tests filtrados de lo tuyo con test-without-building, sin recompilar; las pruebas de calculadoras y widget una sola vez antes del PR.
- Simulador con Yala Dev (test@yala-app.pe; no pidas ni busques su contraseña). Permiso para un segundo simulador (tope 2 en la Max y 1 en la Mini) o para el iPhone 14 por DeviceMCP.
- iPhone 14 (es la cuenta real de Jürgen, con TestFlight): no modifiques datos existentes; datos de prueba solo como PRUEBA-… y bórralos antes de cerrar; nada en Compartido ni en grupos; no cierres sesión, no restaures y no desinstales, reinstales ni actualices TestFlight; no conectes ni desconectes integraciones; sin pagos reales. Si sale «el iPhone 14 está ocupado», sigue con el simulador. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cifras y conversión de monedas).
- Commits y PR sin firma de IA. Un solo PR para el lote. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR. Part of YAL-108 (y de YAL-67, YAL-69, YAL-70, YAL-71 y YAL-84) en el cuerpo del PR.
- Al lanzar y al cerrar: borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores que usaste. Sin preguntar.
- Entregable visual: artifact de Claude con capturas antes y después de cada lugar donde aparece la marca (promedio por día, desglose, detalle del día del flujo, comparación con el mes anterior y el widget) y el resultado de las pruebas y sus mutantes. Nunca Markdown ni PDF como entregable.
- Si encuentras otro problema, crea una card nueva para cada ticket nuevo y anótala.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **YAL-67 · dónde va la ≈ del gasto por día**: en la cifra de cabecera (semana tipo o total de los días cortos), no en las barras. Recomendado: lo pide la card y no añade diseño.
2. **YAL-69 · regla por fila**: numerador Σ|dudoso| de la categoría, denominador lo que enseña la fila (su neto). «Otros», subcategorías y etiquetas quedan fuera.
3. **YAL-70 · tramos del flujo**: cada tramo guarda su magnitud dudosa por lado y el agrupado vuelve a medir; las medias (x̄) sin marca.
4. **YAL-71 · VariationChip**: sin marca; solo el importe «vs» lleva la ≈ de su período. Un chip con marca sería diseño nuevo.
5. **YAL-84**: opción A del ticket (el saldo del widget es el de la cuenta). Ya cuadraba: se fija con prueba, sin cambiar código.
6. **Foto del widget**: campo nuevo opcional (`Bool?`) para que una foto vieja se siga leyendo.
