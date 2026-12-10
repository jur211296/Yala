---
id: 2026-12-07-maquetas-presupuestos-ia-2-4
status: done
priority: medium
area: planning
created: 2026-12-07
updated: 2026-12-10
card: tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw, tablero-presupuestos-recomendados-con-ia-utmy, tablero-notificaciones-inteligentes-con-ia-rfmz
source: Pedido de Jürgen (7-dic-2026, sesión 6 de 8 de maquetas 2.4). Diseño en docs/propuestas/presupuestos-ia-2-4/. Lote P12 del roadmap 2.4. Cards tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw, tablero-prediccion-del-gasto-del-mes-en-curso-de-c5dg, tablero-presupuesto-que-se-adapta-a-tus-ingresos-ro56, tablero-presupuestos-recomendados-con-ia-utmy y tablero-notificaciones-inteligentes-con-ia-rfmz. Recoge tickets/backlog/cashflow-spend-prediction.md, budget-tied-to-income-or-expense.md y ai-recommended-budgets.md
---
# Presupuestos y avisos con IA (2.4)

**Elegido por Jürgen el 2026-12-09** (t2331u): «Sobre los presupuestos y avisos con IA vamos con todo lo recomendado».
Se construye la recomendación tal como está escrita abajo: **A1 con P1**, la predicción desde el primer mes con rango
(`historial`), dentro de la línea (`prediccion`), el límite que puede seguir una regla que la persona elige (`adapta`),
suena solo «a punto de pasarte» (`avisos`) y al encender los avisos inteligentes se quitan los umbrales de 50, 75 y 90 %
(`umbrales`). Maquetas: https://claude.ai/artifact/ELMy5zGd1MTxGgDd7GeQoj (fuente:
`docs/propuestas/presupuestos-ia-2-4/index.html`).

En tres lotes a la vez: lote 1 (predicción, card `tablero-prediccion-del-gasto-del-mes-en-curso-de-c5dg`), lote 2 (la
regla del límite) y lote 3 (la IA y los avisos), que pasa este ticket a `done/` al cerrar.

**Lote 1, hecho (2026-12-09):** motor en `Yala/App/Logic/PrediccionGasto/`; fila y hoja de la línea del Flujo de caja
(sustituye a «Al ritmo de este mes llegarías a…»), fila y detalle del presupuesto. Dos cosas decididas sin consultar:
(1) el límite del presupuesto sale de `Budget.limitAmount` detrás de `PrediccionGastoEntrada.limiteParaPrediccion`
hasta que el lote 2 tenga el cálculo único del límite del mes: el lote 2 lo cambia ahí; (2) «Para llegar, unos S/ X por
día» usa la cifra del cupo del día que el detalle ya enseña (`DailyAllowanceLogic`), para que la misma tarjeta no diga
dos cantidades por día. Solo predicen los presupuestos mensuales en su mes en curso.

## Qué cambia para la persona (A1 · P1)

1. **Predicción en cada línea del Flujo de caja** (mes en curso, gastos). Bajo la barra: «Cierras en ~S/ 1,160.00 ·
   S/ 260.00 sobre lo planeado» (ámbar si pasa lo planeado, verde si queda por debajo), con la parte predicha rayada y
   el rango marcado. Lo que tiene pago planificado: «Cierra en S/ 379.80: pagos planificados». Los ingresos no se
   predicen por ritmo.
2. **Cómo se predice.** Lo gastado hasta hoy + lo que la persona suele gastar del día siguiente a fin de mes en sus meses
   anteriores (curva por día del mes y día de la semana), sin los gastos aislados que ya detecta
   `FlujoProyeccionInteligente`. Sale cifra y rango. Reemplaza a la cuenta en línea recta de
   `FlujoDetalleLineaLogica.ritmo` («Al ritmo de este mes llegarías a ~S/ X», hoy en rojo y solo en la hoja).
3. **Con poca historia** (`historial`, recomendado: desde el primer mes con rango). Con 1 mes completo: «Cierras entre
   S/ 950.00 y S/ 1,450.00 · Poca certeza: solo tienes un mes de registros». Con 3 y 12 meses, el rango se estrecha.
   Con menos de un mes: sin predicción y un aviso «Desde el 1 de enero…».
4. **Predicción en cada presupuesto** (detalle y fila): la misma cifra, «Para llegar, unos S/ 16.92 por día de aquí al
   31» cuando se pasa.
5. **El límite puede seguir una regla** (`adapta`, recomendado: tú eliges). En el editor, «¿Cómo se fija el límite?»:
   un monto fijo · según lo que ganas (un porcentaje de los ingresos del mes: lo cobrado más los ingresos fijos que
   detecta el Flujo de caja; si uno no llega, el límite baja ese día y se dice) · según lo que gastas (gasto típico de 3
   meses sin aislados, se recalcula el 1 de cada mes). La regla se recalcula sola: la eligió la persona.
6. **Lo que propone la IA solo se sugiere** (`autonomia: Solo sugiere`). En el detalle del presupuesto, tarjeta
   «Sugerencia de tu IA · Te propongo S/ 1,050.00» con su porqué y «Usar S/ 1,050.00» / «Ahora no» («No te lo vuelvo a
   proponer hasta enero»). Usarla cambia el límite desde el mes en curso; los meses pasados no cambian.
7. **Presupuestos para ti** (Planificación › Presupuestos): lista de ajustes y presupuestos nuevos que propone la IA,
   cada uno con su porqué y casilla; «Crear 2 y ajustar 1». Con 1 mes de historia, solo presupuestos nuevos; con menos,
   vacío explicado.
8. **Avisos inteligentes** con el lenguaje de la sesión 1 (`docs/propuestas/notificaciones-2-4/`): «A punto de pasarte»
   y «Ritmo alto» son *Te conviene saber* (ámbar); «Buena racha», *Para tu registro* (gris, sin sonido). Suena solo «a
   punto de pasarte» (`avisos`), con botones «Ajustar a S/ 1,050.00» (abre el editor con el monto escrito) y «Ver en qué
   se fue». Reglas: a punto, cuando la predicción pasa el límite y quedan ≥ 7 días, uno por presupuesto y período; ritmo
   alto, +25 % sobre lo normal a esa altura del mes, uno por línea al mes; buena racha, segundo mes seguido dentro, uno
   al mes. Con 1 mes de historia, solo «a punto» y desde el 90 %; sin historia, solo el aviso del 100 %. Respetan el
   silencio de la sesión 1.
9. **Umbrales de hoy** (`umbrales`, recomendado): al encender los avisos inteligentes se quitan los de 50, 75 y 90 %; el
   de 100 % se queda.
10. **Pro (P1)**: gratis la predicción, la regla del límite y los avisos calculados; Pro las sugerencias de la IA,
    «Presupuestos para ti» y la frase de consejero de la IA en avisos y en la hoja de la línea. Sin Pro, el presupuesto
    pasado sigue ofreciendo «Ajusta el límite a lo real» (cálculo) y una línea discreta hacia Pro.

## Lotes

- **Lote 1 (M) · predicción.** Pieza nueva en `Yala/App/Logic/` (curva del mes por historia, sin aislados, con rango y
  nivel de certeza) reusando `FlujoProyeccionInteligente`; fila del Flujo de caja (`Yala/App/Views/Reports/CashFlow/`),
  hoja de la línea (sustituye `FlujoDetalleLineaLogica.ritmo`), fila y detalle del presupuesto
  (`BudgetRowView`, `BudgetDetailView`). Textos en su `.strings` propio, 16 idiomas.
- **Lote 2 (M) · la regla del límite.** `Budget` gana cómo se fija el límite (fijo, % de ingresos, gasto típico) y el
  porcentaje; esquema de iCloud (`Cloudkit Schemas/`) y regla de `.claude/rules/swiftdata-cloudkit.md`; el editor
  (`BudgetEditorView`); el cálculo del límite del mes en un solo sitio que usan Planificación, Panel, Salud financiera
  y widgets. **Pasa por el revisor con checklist** (dinero, migración).
- **Lote 3 (M) · IA y avisos.** Tarea nueva de IA en el gateway (`ProxyClientFactory.makeOpenAI(task:)`, cuota de
  Pro) y su prompt en `InsightsLLMService`; tarjeta de sugerencia y «Presupuestos para ti»; reglas de avisos en
  `BudgetAlertService` y su lugar en la Bandeja de la sesión 1; ajustes de notificaciones. Depende del lote de avisos de
  la sesión 1.

## Criterios de aceptación

- La predicción de una línea no cambia si se agrega un gasto aislado de un mes anterior; sí si se agrega uno del mes.
- Con el escenario del artifact (Comida fuera, S/ 612.40 al 14 de diciembre, viernes y sábados al 58 %, una cena de
  S/ 186.00 aislada), la predicción queda más cerca del cierre real que la línea recta.
- Con < 1 mes completo no sale ninguna predicción ni aviso inteligente; con 1 mes sale el rango y «poca certeza».
- Ningún límite cambia sin que la persona toque «Usar» o «Ajustar», salvo la regla que eligió; un límite por regla
  cuadra en Planificación, Panel, Salud financiera y widget.
- Dos teléfonos con la regla «según lo que ganas» calculan el mismo límite (se deriva, no se guarda por mes).
- Los avisos respetan uno por presupuesto y período y las horas de silencio; nunca rojo.
- Sin Pro (P1): predicción, regla y avisos calculados funcionan; la IA muestra su línea hacia Pro y no llama al servidor.

## Pruebas previstas

- Unit: la curva y el rango con 0, 1, 3 y 12 meses; aislados fuera; pagos planificados por su monto; el límite por regla
  (ingreso que no llega, cambio de mes, medianoche del día 1 con el `-1s` de `CLAUDE.md`); reglas de cada aviso y su
  tope; corte de Pro.
- XCUITest: fila del Flujo de caja con la predicción (semilla nueva con 3 meses de historia y un aislado); detalle del
  presupuesto con «Usar» y «Ahora no»; editor con las tres reglas; «Presupuestos para ti» con «Crear 2 y ajustar 1».
- Device-QA en el iPhone: un aviso «a punto de pasarte» real con la app cerrada.

## Fuera de alcance

- Que la IA cambie límites sola (propuestas B y C del artifact), salvo que Jürgen las elija.
- Presupuestos de ingresos (metas que alcanzar).
- Mover lo que sobra de una buena racha a ahorros.

## Hecho (lote 3, 2026-12-10)

Construido en el PR del lote 3 (IA y avisos), tal como la recomendación A1 + P1:

- **Sugerencia de tu IA** en el detalle del presupuesto: «Te propongo S/ X» con su porqué, «Usar S/ X» (cambia el límite
  desde el mes en curso; los meses pasados conservan el suyo en lo que calcula este lote) y «Ahora no» (no vuelve hasta
  el 1 del mes siguiente). Sin Pro: «Ajusta el límite a lo real» calculado, que abre el editor con el monto escrito, y una
  línea hacia Pro, sin llamar al servidor.
- **Presupuestos para ti** (entrada en Planificación › Presupuestos): ajustes y presupuestos nuevos con su porqué y su
  casilla, y «Crear 2 y ajustar 1». Con un mes de historia, solo nuevos; con menos, el vacío explicado. Las cifras las
  calcula la app; la IA elige y explica (tarea `budgets.suggest`, Pro, cubo `insights`; escrita en el gateway, sin
  desplegar).
- **Avisos inteligentes** de presupuestos mensuales, con su interruptor en Perfil › Notificaciones (apagado de fábrica):
  «A punto de pasarte» (suena, botones «Ajustar a S/ X» y «Ver en qué se fue»), «Ritmo alto» y «Buena racha» (sin
  sonido), con las reglas y los topes del punto 8; al encenderlos se quitan los umbrales de 50, 75 y 90 %. Van a
  Bandeja › Avisos y respetan el silencio.

Pendiente fuera de este lote: la predicción buena (lote 1) sustituye a la mínima de `PrediccionDelPresupuesto`; la
gráfica del historial del presupuesto sigue pintando los meses pasados con el límite de hoy; la frase de consejero de la
IA dentro de la notificación y en la hoja de la línea del Flujo de caja no está.
