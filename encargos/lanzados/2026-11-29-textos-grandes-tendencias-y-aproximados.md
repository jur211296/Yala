Yala
# Texto grande en Tendencias y Flujo de caja, «≈» en hormiga y presupuestos del Resumen, primera fila del filtro de categorías y aviso de ejemplo en los 16 idiomas
---
toca: Yala/App/Views/Statistics/TrendsTabView.swift,Yala/App/Views/Statistics/Components/WeekdayBarChart.swift,Yala/App/Views/Reports/CashFlow/CashFlowDetailLineRow.swift,Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift,Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift,Yala/App/Views/Reports/CashFlow/DetalleLinea/FlujoDetalleLineaSeisMesesView.swift,Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift,Yala/App/Logic/ResumenOpcionB/ResumenOpcionBLogic.swift,Yala/App/Logic/Calculators/AntExpensesCalculator.swift,Yala/App/Views/Records/QuickFilters/RecordsQuickCategorySheet.swift,Yala/App/Views/Records/QuickFilters/RecordsQuickCategoryDetentLogic.swift,Yala/App/Views/Settings/AtajoBanco/BankNoticeChoiceLogic.swift,Yala/App/Views/Settings/AtajoBanco/BankNoticeBankView.swift,Yala/App/Views/Settings/AtajoBanco/BankNoticesView.swift,Yala/App/Logic/AtajoBanco/BankNoticeStatus.swift,Yala/Utils/L10n+CapturaAtajoParte2.swift,Yala/Resources/de.lproj/Localizable.strings,Yala/Resources/en-GB.lproj/Localizable.strings,Yala/Resources/en.lproj/Localizable.strings,Yala/Resources/es-419.lproj/Localizable.strings,Yala/Resources/es-AR.lproj/Localizable.strings,Yala/Resources/es-ES.lproj/Localizable.strings,Yala/Resources/es.lproj/Localizable.strings,Yala/Resources/fr.lproj/Localizable.strings,Yala/Resources/it.lproj/Localizable.strings,Yala/Resources/ja.lproj/Localizable.strings,Yala/Resources/nl.lproj/Localizable.strings,Yala/Resources/pl.lproj/Localizable.strings,Yala/Resources/pt-BR.lproj/Localizable.strings,Yala/Resources/pt-PT.lproj/Localizable.strings,Yala/Resources/pt.lproj/Localizable.strings,Yala/Resources/zh-Hans.lproj/Localizable.strings,YalaTests/TextosGrandesTendenciasYAproximados/,YalaUITests/TextosGrandesTendenciasYAproximados/,YalaTests/AvisosCorreosBancoRestos/,YalaUITests/AvisosCorreosBancoRestos/,tickets/backlog/2026-11-28-textos-grandes-tendencias-y-aproximados.md,tickets/done/2026-11-28-textos-grandes-tendencias-y-aproximados.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/arreglos-finde-flujo-de-caja-y-detalles, Yala/arreglos-finde-idioma-bienvenida-y-tutoriales, Yala/finde-estadisticas-planificacion-prueba-pro-y-ajustes
---

Decisión de Jürgen (28-nov-2026, 17:58 Lima; t2058u): encolar al final de la cola global este lote de hallazgos, sin reordenar.

## Contexto
Cuatro hallazgos que las sesiones dejaron fuera, propuestos el 28-nov a las 17:56 Lima. Siguen abiertos: se comprobó en el tablero de Yala 2.3, en las cards done y en los PR recientes de `origin/2.3` que no hay un arreglo posterior que los cierre. Lo que sí está hecho es otra cosa, y no se vuelve a hacer:

1. **Texto al máximo en Tendencias y Flujo de caja** (hallazgo `h-6ffb9944e8`, cierre del PR #1219, «Arreglos 2.3 (2 de 3): Flujo de caja con textos y texto grande al día»). Ese PR ya arregló el detalle de una línea que se salía, los totales que se cortaban y el eje de fechas de Tendencias. Quedó fuera, y sigue fuera: con texto al máximo, las gráficas «Entradas y salidas» y «gasto por día de la semana» se pisan las etiquetas; el saldo grande de Tendencias sale cortado («S/ 7…70»); algunos nombres de línea del Flujo de caja se parten con guion («Manteni-miento») y el mes del detalle de línea dice «noviem-bre». Archivos: `TrendsTabView.swift`, `WeekdayBarChart.swift`, `CashFlowDetailLineRow.swift`, `CashFlowCellDetailSheet.swift`, `CashFlowMonthDetailView.swift`, `FlujoDetalleLineaSeisMesesView.swift`.
2. **Falta el «≈» en el Resumen** (hallazgo `h-34d50c409a`, cierre del PR #1155). El total de gastos hormiga y los importes de presupuestos y de pendientes («lo que falta pagar») del Resumen no llevan «≈» cuando la tasa es aproximada. El ritmo de los gastos hormiga se dejó sin «≈» a propósito (decisión 31 de 2.3: esa marca solo dice «convertido con una tasa aproximada»); este punto no es el ritmo, es el total y los montos de presupuestos y pendientes. Hoy `ResumenOpcionBLogic` solo pasa `isApproximate` en la acción de gasto diario que sube; `money(_:isEstimate:)` de `ResumenOpcionBViews` se llama sin esa señal en hormiga, presupuestos y pendientes. El ticket `tickets/done/fx-approximate-mark-missing-on-secondary-surfaces.md` cubrió otras superficies en septiembre, no estas del Resumen de noviembre.
3. **Primera fila del filtro de categorías de Registros** (hallazgo `h-d64823b16c`, cierre del PR #1153). El ticket `tickets/done/2026-11-23-filtro-categoria-registros-detent-large.md` ya resolvió que las subcategorías quedaban fuera de la vista a media altura (la hoja sube a grande). El resto que quedó: tras esa bajada o subida automática, la primera fila queda medio tapada por la barra de la hoja; para elegir otra de esa fila hay que subir un poco. La rejilla y un grupo de subcategorías no caben juntos en un iPhone. Archivos: `RecordsQuickCategorySheet.swift`, `RecordsQuickCategoryDetentLogic.swift`.
4. **El aviso de ejemplo sigue en español en los 16 idiomas** (hallazgo `h-997e04e09c`, cierre del PR #1159). El ticket `tickets/done/2026-11-24-aviso-de-ejemplo-en-la-moneda-de-la-region.md` ya puso la moneda que toca (soles en Perú, ISO y decimales de la moneda principal fuera). Quedó escrito: «El texto del ejemplo sigue en español en los 16 idiomas, como antes». Sigue hardcodeado: `BankNoticeChoiceLogic.sampleText` arma «Tu banco / Pagaste … en CAFE CENTRAL…» en español, y `BankNoticeSamples` en `BankNoticeStatus.swift` tiene los textos de los bancos de Perú.

## Qué se pide
1. Antes de cada punto, comprueba en `origin/2.3` (y, si el PR #1219 aún no entró, sobre esa rama) que sigue pasando. Si ya está resuelto, anótalo como «ya estaba hecho» con la evidencia y no lo toques.
2. **Tendencias con texto al máximo:** las etiquetas de «Entradas y salidas» y de «gasto por día de la semana» no se pisan; el saldo grande se lee entero (no «S/ 7…70»). Con texto normal no cambia el diseño.
3. **Flujo de caja con texto al máximo:** los nombres de línea no se parten con guion (p. ej. «Mantenimiento», no «Manteni-miento») y el mes del detalle de línea tampoco («noviembre», no «noviem-bre»). Con texto normal no cambia el diseño.
4. **«≈» en el Resumen:** el total de gastos hormiga y los importes de presupuestos y de pendientes llevan «≈» cuando alguna tasa de esa cifra es aproximada, y no lo llevan cuando es exacta. El ritmo de los hormiga se queda como está (sin «≈», decisión 31). No reabras el debate de marcar cada fila de un desglose (`fx-category-totals-unmarked`).
5. **Filtro de categorías:** con la hoja ya grande (o tras la bajada automática), la primera fila se ve y se puede elegir entera, sin que la barra de la hoja la tape. La rejilla y un grupo de subcategorías se pueden usar en un iPhone sin perder la primera fila.
6. **Aviso de ejemplo:** el texto está en el idioma de la app en los 16 idiomas (traducción revisada, español neutro latinoamericano en `es-419` y `es`). Fuera de Perú se mantiene la moneda y el comercio genérico ya decididos; en Perú, los ejemplos de cada banco también se traducen. Actualiza las pruebas de `YalaTests/AvisosCorreosBancoRestos/` y `YalaUITests/AvisosCorreosBancoRestos/` que hoy esperan el texto en español.
7. Pruebas de regresión de cada punto en `YalaTests/TextosGrandesTendenciasYAproximados/` y, cuando el cambio se ve, XCUITest o snapshot en `YalaUITests/TextosGrandesTendenciasYAproximados/` (texto al máximo en el iPhone SE para los puntos 2, 3 y 5; un caso con tasa aproximada y uno exacto para el punto 4; un idioma que no sea español para el punto 6).
8. Crea `tickets/backlog/2026-11-28-textos-grandes-tendencias-y-aproximados.md` con lo hecho y muévelo a `tickets/done/` al cerrar; actualiza `docs/TICKETS.md` al final, después de rebasear.

## Cómo trabajar
- Este encargo corre **después** de «Arreglos 2.3 (2 de 3): Flujo de caja…» (PR #1219, misma zona de Tendencias y Flujo de caja), de «Arreglos 2.3 (3 de 3)» (los `Localizable.strings` de la app) y del lote 5 de 2.3 (toda `Yala/App/Views/Statistics` y otra vez los textos). Si el PR #1219 aún no está en `origin/2.3`, espera a que entre o rebasea sobre esa rama antes de tocar esos archivos: este lote continúa lo que ese PR dejó fuera. Arranca sobre `origin/2.3` actualizado, en tu worktree. Dependencias: la sesión arranca ya sobre la rama base, sin esperar CI ni merge del PR anterior; justo antes de abrir el PR, `git fetch` y un solo rebase sobre `origin/2.3`, y build y simulador una vez después. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge.
- Antes de cada arreglo, comprueba en `origin/2.3` que el problema sigue ahí. Si ya está resuelto, no lo toques: anótalo en el cierre como «ya estaba hecho» con la evidencia.
- Pipeline serial: limpiar (simuladores muertos, DerivedData y cachés de worktrees cerrados), build `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, pruebas, apagarlo y limpiarlo.
- Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
  - Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
- **Dispositivos:** en la Mini, un solo simulador. Tienes permiso explícito para usar un segundo simulador en la Max (además del de otra sesión; tope 2 allí) si lo necesitas, o el **iPhone 14** («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP. El iPhone tiene candado de flota (ADR-132): si sale «el iPhone 14 está ocupado por …», sigue con un simulador y no reintentes en bucle (`python3 ~/.claude/hooks/candado_dispositivo.py estado` para ver quién lo tiene).
- Sin cambios de esquema de SwiftData, CloudKit ni Supabase; si crees que hace falta uno, es pregunta vital para Jürgen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Modelo: Opus. Fable está prohibido en este encargo.
- Cards del tablero de Yala 2.3: búscalas por título con `tablero listar --proyecto yala --version 2.3 --buscar "<texto>"`; al terminar, muévelas a «in qa» con nota del PR (o a done si ya estaban hechas).

## Qué NO hay que tocar
- Nada fuera de `toca:`. Si un arreglo pide otro archivo, anótalo en el cierre como pendiente y sigue con lo demás.
- No cambies el aspecto con el tamaño de texto normal salvo lo que pide cada punto.
- No reabras el ritmo de los gastos hormiga ni los desgloses por categoría sin marca.
- `Yala/App/Views/Transactions/NewTransactionView.swift`, `Yala/Utils/AmountInputHelper.swift` y `Yala/App/Views/Panel/PanelView.swift` (pulido de Presupuestos y textos, y el lote de período y animación).
- No reordenar la cola ni ampliar el lote.

## Cierre
- Antes y después de cada punto, con texto normal y al máximo cuando aplique, en un **artifact visual de Claude** enlazado en el cierre. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- Base 2.3, un solo PR, **sin firma de IA en commits ni PR** (el hook la rechaza), con auto-merge activado; cierra sin quedarte esperando: los conflictos los relanza el vigía.
- Lo vital, según el modo fijado al arrancar: en semiautónomo preguntas y esperas con la sesión viva; en nocturno dejas un checkpoint recuperable y una card «Espera decisión» para Jürgen, sin mergear ni subir lo incompleto. Lo menor, con la opción recomendada, en «Decidido sin consultar».
- Cierre autónomo con `/cerrar-total` cuando el trabajo esté completo y el modo lo permita, con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con su motivo o «Nada», y el link del artifact. `BLOQUEANTE:` solo si algo de verdad no puede seguir sin Jürgen. Español neutro latinoamericano.

## Paso 0 — decisiones (resueltas en autónomo (bypass), nocturno)

1. **«≈» en el Resumen (punto 4): no se toca, queda pendiente con su plan.** Medido en `origin/2.3`: el total hormiga lo
   pinta `InsightsTabView.antExpensesCard` (`AmountText` sin `isEstimate`), la entrada de «Para decidir hoy» la arma
   `InsightsTabView.decideActions`, y las cifras salen de `InsightsCalculator` (pendientes con `convertedAmount`, sin
   calidad de tasa) y de `BudgetsViewModel.calculateSpending` (presupuestos). Los tres están fuera de `toca:`, y
   Planificación tampoco marca «≈» en lo gastado de un presupuesto: marcarlo solo en el Resumen haría que la misma cifra
   salga con y sin marca. El encargo dice «si un arreglo pide otro archivo, anótalo como pendiente y sigue».
2. **Aviso de ejemplo (punto 6): se enseña traducido; el lector sigue leyendo el original en español.** Las reglas del
   lector (`BankNoticeRules`) solo entienden español: traducido, «Probar» diría «No entendimos este aviso» en el
   simulador y en los iPhone sin Apple Intelligence. Mismo importe, moneda, comercio y tarjeta en las dos versiones, así
   que el resultado que se enseña coincide con el texto que se ve. Las claves van en `CapturaAtajoParte2.strings` (su
   tabla; la regla de l10n dice que el catálogo no se reserva en `toca:`).
3. **Texto normal sin cambios**: cada arreglo se activa solo con tamaños de accesibilidad (`isAccessibilitySize`), y se
   comprueba con capturas antes/después a tamaño normal.
4. **Partir con guion**: se evita dejando que el nombre ocupe más líneas sin cortar palabras (sin `minimumScaleFactor`
   que encoja todo), con el criterio de cada pantalla medido en las capturas.
