Yala
# Flujo de caja con préstamos de personas y estabilización de dos pruebas inestables
---
escrito: 2026-12-21
toca: Yala/App/Logic/MonthEndBalanceLogic.swift, Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, Yala/App/Logic/CashFlowMonthSummaryLogic.swift, Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift, YalaTests/CashFlowPlanViewModelTests.swift, YalaTests/PrestamosFlujo20261221/, YalaTests/BugsBarridoBuild8/SaldoPanelConGuardadosSeguidosTests.swift, YalaUITests/DividirBoletaSinGrupo/DividirBoletaSinGrupoUITests.swift, capturas/2026-12-21-tanda-ios-flujo-prestamos/, tickets/backlog/cash-flow-month-end-ignores-person-loans-dated-this-month.md, tickets/done/cash-flow-month-end-ignores-person-loans-dated-this-month.md
esfuerzo: high
cierre: cierra-sola
pruebas-ui: si
pruebas-pesadas: si
---

## Contexto
Lote nocturno de 2.4 con dos tareas acotadas y sin decisiones pendientes de Jürgen:

1. **Card YAL-126 · Flujo de caja: el préstamo con persona entra en el total pero sin fila propia**
   Ticket: `tickets/backlog/cash-flow-month-end-ignores-person-loans-dated-this-month.md`.
   `PrestamosEnFlujo` ya suma en `CashFlowPlanViewModel` lo que te devuelven en su fecha y lo quita al saldarse, pero quedaron fuera tres piezas:
   - **«Al 30» del mes en curso:** `MonthEndBalanceLogic` no suma el préstamo fechado este mes, así que el saldo de fin de mes del Flujo y el del Panel difieren mientras el préstamo está abierto.
   - **Fila propia:** el importe entra en el total de Ingresos del mes pero no pinta fila (por ejemplo, «Diego te devuelve S/ 350.00»).
   - **Préstamo sin fecha:** la maqueta lo muestra al final del mes, en gris y fuera del «te queda». La regla ya existe en `PrestamosLogic`; falta proyectarlo/pintarlo en la vista del mes.

2. **Card YAL-668 · Pruebas inestables en CI** (escrita el 2026-12-21)
   - `YalaTests/BugsBarridoBuild8/SaldoPanelConGuardadosSeguidosTests.swift` (`withSavesNonStop_theBigBalanceComesOut`): da 8 s de reloj al Panel y en runners del CI va al límite (falla en ~17 s). Medir el saldo por número de guardados en lugar de reloj, o dar margen realista para CI, sin perder su capacidad de cazar el fallo original (debe fallar si se quita `PanelHeroFigureLogic.showsHero`).
   - `YalaUITests/DividirBoletaSinGrupo/DividirBoletaSinGrupoUITests.swift` (`test_groups_equalSplit_noNewGroup`): contó 1 grupo antes y 2 después porque el segundo grupo de la semilla queda fuera de pantalla. Contar por nombre o desplazar hasta verlos todos antes de contar.

## Qué se pide
- Para YAL-126: completar las tres piezas del Flujo de caja con pruebas unitarias (con mutante) en `YalaTests/PrestamosFlujo20261221/` y `YalaTests/CashFlowPlanViewModelTests.swift`, mover el ticket de `tickets/backlog/` a `tickets/done/`, y tomar capturas antes/después en `capturas/2026-12-21-tanda-ios-flujo-prestamos/`.
- Para YAL-668: estabilizar ambas pruebas sin tocar código de la app para ese punto; confirmar que `SaldoPanelConGuardadosSeguidosTests` sigue cazando el fallo si se quita `showsHero`, y correr la prueba de boleta 5 veces seguidas en verde.

## Qué NO hay que tocar
- No tocar `webapp/` ni `gateway/`.
- Para YAL-668 no modificar código de la app (solo los dos archivos de prueba).
- No tocar `TipoAviso24.swift` ni notificaciones (eso pertenece a otra card).

## Cómo trabajar (común)
- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. NADA entra en `1.0`.
- Antes de tocar nada, confirma cada punto contra `origin/2.4`.
- Tanda nocturna: nadie contesta preguntas: elige lo recomendado (salvo que algo implique gastar dinero aparte del plan o tocar seguridad/producción, en cuyo caso deja checkpoint y no lo hagas).
- Como YAL-126 toca saldos de fin de mes, pasa por el revisor con checklist antes de abrir el PR.
- **Compilar una vez y probar sin recompilar:** compila UNA sola vez con `xcodebuild build-for-testing` (simulador por su id, no genérico, y `-derivedDataPath` propio) y corre los tests filtrados con `test-without-building -only-testing:...` sobre esa compilación. Recompila solo cuando cambie el código y borra el DerivedData propio al cerrar.
- **Reglas de seguridad del iPhone 14 y Yala Dev:** tienes permiso explícito para usar un segundo simulador (tope: 2 en la Max, 1 en la Mini) o el iPhone 14 por Device MCP, siempre solo en **Yala Dev** (nunca el iPhone personal ni datos reales en TestFlight) y borrando cualquier dato de prueba y apagando simuladores al cerrar.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de `~/Yala`. Ninguna espera de más de 3 min sin escribir avance.
- Si la sesión pasa de 5 compactaciones, cierra lo estable con un PR parcial y deja un encargo de continuación en «Lista para lanzar».
- Deja el PR en cola de auto-merge y cierra apenas el PR queda abierto con el CI en marcha: NO esperes a que el CI esté verde ni a que el PR entre, ni esperes a ningún otro PR.

## Cierre
Cierra sola con `/cerrar-total` apenas el PR quede abierto con auto-merge activo y CI en marcha (cards YAL-126 y YAL-668).
Entrega un artifact visual de Claude al cierre (nunca Markdown ni PDF).
Incluye siempre las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: las tres piezas de YAL-126 y las dos pruebas de YAL-668 van juntas.
Por qué: comparten base, son acotadas y no chocan con nadie (`turno_merge.py ver`: vía libre). Alternativa descartada: partirlo en dos PR, que duplica gate y CI.

**D2 · ¿«Al 30» suma siempre el préstamo fechado este mes?** → Solo si el saldo no lo cuenta ya.
Por qué: al prestar, el puente deja lo prestado en la cuenta de Grupos (`GroupTransactionBridge`, caso C), y con «Incluir grupos en saldo total» encendido (lo de fábrica) esa cuenta suma: sumar además la devolución contaría el mismo dinero dos veces. Hoy el cierre del Flujo ya lo cuenta doble. La señal es exacta y por préstamo: su registro vive en una cuenta de Grupos que ese saldo suma. Alternativa descartada: sumarlo siempre, que iguala las dos pantallas en una cifra inflada.

**D3 · ¿Dónde se suma?** → En `ProjectedFlowBuilder`, como las ventas en cuotas, y el motor del Flujo recibe los préstamos aparte.
Por qué: «Al 30», el Panel, Tendencias y el widget heredan la misma pieza. Aparte y no como pago pendiente, porque un cobro sin categoría de monto parecido al sueldo lo daría por cubierto. Alternativa descartada: sumarlo solo en `MonthEndBalanceLogic`, que lo separaría de «Ver proyectado». Toca `CashFlowProjectionCalculator`, fuera del `toca:`; nadie más lo tiene.

**D4 · ¿Cómo cuadra el mes si el préstamo entra en Ingresos pero el saldo ya lo contaba?** → Con un motivo propio en «Otros movimientos del saldo»: «Préstamos que tu saldo ya cuenta».
Por qué: el mes tiene que cuadrar siempre, y el motivo de Grupos dice «Parte de gastos de grupo que no es tuya», que aquí sería falso. Alternativa descartada: sacarlo del total de Ingresos, que contradice la maqueta.

**D5 · ¿Dónde va cada fila?** → Con fecha, bajo las líneas de su lado («Diego te devuelve» en Ingresos, «A mamá» en Gastos), con su día. Sin fecha, al final de su sección del mes en curso, en gris, con «Sin fecha» y sin sumar.
Por qué: es lo que pide la maqueta y los textos ya existen en los 16 idiomas. Las filas informan; no abren nada.

**D6 · Préstamo vencido este mes y sin devolver** → Se espera mañana, como un pago planificado vencido.
Por qué: es la regla del resto del flujo, y así las dos pantallas coinciden también el último día del mes.

**D7 · Ingresos y Gastos del Panel y Tendencias** → No cuentan el préstamo; solo el saldo.
Por qué: decisión de la maqueta: «prestar no es gasto y que te devuelvan no es ingreso», y es lo que ya hacen las ventas «Me están devolviendo».

**D8 · La prueba del saldo del Panel** → Se mide por número de guardados, no por segundos. **La de la boleta** → compara los nombres de todos los grupos, desplazando la lista hasta el final.
Por qué: un runner lento hace menos guardados en 8 s; y contar tarjetas visibles depende de cuántas caben. Alternativa descartada: subir plazos, que solo aplaza el rojo.
