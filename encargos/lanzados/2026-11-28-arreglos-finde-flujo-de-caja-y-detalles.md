Yala
# Arreglos 2.3 (2 de 3): Flujo de caja con textos y texto grande al día, y detalles menores del barrido de la build 7
---
toca: Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift,Yala/App/Views/Reports/CashFlow/CashFlowDetailLineRow.swift,Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift,Yala/App/Views/Reports/CashFlow/DetalleMes/,Yala/App/Views/Shared/ProjectedFlowViews.swift,Yala/App/Logic/Calculators/ProjectedFlowCalculator.swift,Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift,Yala/Utils/L10n+ProjectedFlow.swift,Yala/Utils/L10n+UXAudit22Lote18Decididas.swift,Yala/Utils/L10n+UXAudit22Lote11Decididas.swift,Yala/App/Views/Statistics/TrendsTabView.swift,Yala/App/Views/Panel/Sections/PanelThematicSection.swift,Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift,Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/,Yala/App/Views/Accounts/,Yala/App/Views/Transactions/TransactionSuccessView.swift,Yala/Resources/de.lproj/Localizable.strings,Yala/Resources/en-GB.lproj/Localizable.strings,Yala/Resources/en.lproj/Localizable.strings,Yala/Resources/es-419.lproj/Localizable.strings,Yala/Resources/es-AR.lproj/Localizable.strings,Yala/Resources/es-ES.lproj/Localizable.strings,Yala/Resources/es.lproj/Localizable.strings,Yala/Resources/fr.lproj/Localizable.strings,Yala/Resources/it.lproj/Localizable.strings,Yala/Resources/ja.lproj/Localizable.strings,Yala/Resources/nl.lproj/Localizable.strings,Yala/Resources/pl.lproj/Localizable.strings,Yala/Resources/pt-BR.lproj/Localizable.strings,Yala/Resources/pt-PT.lproj/Localizable.strings,Yala/Resources/pt.lproj/Localizable.strings,Yala/Resources/zh-Hans.lproj/Localizable.strings,YalaTests/FlujoConsumidores/FlujoConsumidoresParidadTests.swift,YalaTests/ArreglosFinde23Flujo/,YalaUITests/ArreglosFinde23Flujo/,tickets/backlog/2026-11-27-arreglos-finde-flujo-de-caja-y-detalles.md,tickets/done/2026-11-27-arreglos-finde-flujo-de-caja-y-detalles.md
esfuerzo: medium
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/ci-ui-rojo-y-testflight-2-3-build-12
---

Decisión de Jürgen (27-nov-2026, ~13:50 Lima; t2021u): encolar **después** del TestFlight de la build 12 los tres bugs reales de la app y todos los arreglos menores del backlog de 2.3, en lotes acotados, para lanzar 2.3 el lunes sin cards de 2.3 abiertas y no arrastrarlos a 2.4. Este es uno de tres lotes que se reparten las zonas de código para no chocar.

## Contexto
Cinco cards del backlog de 2.3 (títulos exactos en el tablero):
1. **«Flujo de caja: "Ingresos no considerados" del mes en curso enseña S/ 0 con un fijo por llegar»**. Con la proyección inteligente (19-nov), un ingreso fijo detectado que aún no llega hace aparecer la fila «Ingresos no considerados» en el mes en curso; `CashFlowMonthDetailView.uncategorizedRow` pinta `realAmount` (0) mientras el total de Ingresos ya suma lo proyectado.
2. **«Flujo de caja: un ingreso de un mes pasado dice "Te falta recibir"»**. En `CashFlowDetailLineRow.trailingLabel`, rama `isIncome` (`L10n.UXL18.toReceive` en `Yala/Utils/L10n+UXAudit22Lote18Decididas.swift`). En un mes cerrado debe decir en pasado; molde de `CashFlowDetailLineRow.expenseLabel(isOver:monthIsPast:)` (el gemelo de gasto «Te quedan» → «Te sobró» ya se arregló). Revisar también `cashFlowPlan.cellDetailPendingIncome` («Te falta recibir %@») en la tabla.
3. **«Ver proyectado: el rótulo no nombra los ingresos fijos detectados»**. Sin plan, «Ver proyectado» suma los ingresos fijos detectados, pero el rótulo de Ingresos sigue diciendo «Estimado con tus pagos planificados» (y el de Saldo, sin gasto variable, también). Texto en `Localizable.strings` y `ProjectedFlowCalculator.Source`; `FlujoConsumidoresParidadTests` hoy fija `incomeSource == .scheduledOnly`.
4. **«Texto al máximo en el iPhone SE: el detalle de una línea del Flujo de caja se sale por la izquierda y dos cifras se cortan»**. Con texto al máximo en el SE: (1) la hoja del detalle de una línea (`CashFlowCellDetailSheet.swift`) es más ancha que la pantalla; (2) «Ver proyectado» de Tendencias (`ProjectedFlowViews.swift`) corta la cifra a «S/ 6….77» y parte «noviembre»; (3) en el detalle del mes (`Yala/App/Views/Reports/CashFlow/DetalleMes/`) la cabecera «Ingresos» se parte en «In-gre-» y corta el monto; (4) el eje de fechas de la gráfica de Tendencias se pisa. Capturas de referencia en la Max: `/Users/max-jur/Claude/entregas/2026-11-19-barrido-qa-2-3-post-flujo/capturas/iphone-se/`.
5. **«Detalles menores del barrido antes de la build 7»**, cuatro detalles visuales: (1) iPhone SE, texto normal: en Panel › Planificación el título «Presupuestos» de la tarjeta se parte con guion; (2) el mismo saldo de una tarjeta sale «S/ -1626.50» en su hoja y «-S/ 1626.50» en Editar cuenta › Tu saldo (unificar al formato de moneda de la app); (3) al guardar un gasto hecho desde un favorito, la pantalla de éxito (`TransactionSuccessView.swift`) ofrece «Favorito» (sin marcar) en vez de «En favoritos», y tocarlo crearía un favorito repetido; (4) Estadísticas › Tendencias › «Tu mes en pocas palabras»: «gastas S/» queda al final de una línea y la cifra en la siguiente (usar espacio que no corta entre símbolo y cifra). Evidencia en la Mini: `~/Claude/entregas/2026-11-23-barrido-qa-2-3-antes-build-7/evidencia/`.

## Qué se pide
1. **Fila «no considerados» del mes en curso:** decide con la opción recomendada (p. ej. lo real más lo que falta, «S/ 0 · faltan S/ 3,000», coherente con el total) y aplícala a las dos filas de «no considerados». Prueba unitaria de la cifra.
2. **«Te faltó recibir» en meses pasados**, en los 16 idiomas, por su accesor en `Yala/Utils/`, también en la tabla si sale en meses pasados. Prueba unitaria del rótulo según mes pasado/en curso.
3. **Rótulo de «Ver proyectado»** que nombre los ingresos fijos detectados (fuente nueva en `ProjectedFlowCalculator.Source` o rótulo combinado), en los 16 idiomas; ajusta `FlujoConsumidoresParidadTests` al nuevo caso.
4. **Texto al máximo en el SE:** ninguna de las cuatro pantallas sale de la pantalla ni corta una cifra (cifras con prioridad de layout, sin partir palabras con guion, eje de fechas con menos marcas si no caben).
5. **Los cuatro detalles de la build 7.** Si el archivo exacto de alguno no está en `toca:`, no lo toques: anótalo en «Saltado o asumido sin preguntar».
6. Textos nuevos o cambiados en los 16 `Localizable.strings` (español neutro latinoamericano en `es`/`es-419`; nada de España salvo en `es-ES`).
7. Crea el ticket del lote `tickets/backlog/2026-11-27-arreglos-finde-flujo-de-caja-y-detalles.md` con lo hecho y muévelo a `tickets/done/` al cerrar; actualiza `docs/TICKETS.md` al final, después de rebasear.

## Cómo trabajar
- Este encargo corre **después** de la subida a TestFlight de la build 12 (`depende:` en la cabecera). Arranca sobre `origin/2.3` actualizado, en tu worktree. Dependencias: la sesión arranca ya sobre la rama base, sin esperar CI ni merge del PR anterior; justo antes de abrir el PR, `git fetch` y un solo rebase sobre `origin/2.3`, y build y simulador una vez después. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge.
- Antes de cada arreglo, comprueba en `origin/2.3` que el problema sigue ahí (desde que se anotó entraron muchos PR). Si ya está resuelto, no lo toques: anótalo en el cierre como «ya estaba hecho» con la evidencia y mueve su card a done.
- Pipeline serial: limpiar (simuladores muertos, DerivedData y cachés de worktrees cerrados), build `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, pruebas, apagarlo y limpiarlo.
- Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva).
  - Antes de compilar en iOS mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
- **Dispositivos:** en la Mini, un solo simulador. Tienes permiso explícito para usar un segundo simulador en la Max (además del de otra sesión; tope 2 allí) si lo necesitas, o el **iPhone 14** («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP. El iPhone tiene candado de flota (ADR-132): si sale «el iPhone 14 está ocupado por …», sigue con un simulador y no reintentes en bucle (`python3 ~/.claude/hooks/candado_dispositivo.py estado` para ver quién lo tiene).
- Sin cambios de esquema de SwiftData, CloudKit ni Supabase; si crees que hace falta uno, es pregunta vital para Jürgen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Modelo: Opus. Fable está prohibido en este encargo.
- Cards del tablero de Yala 2.3: búscalas por título con `tablero listar --proyecto yala --version 2.3 --buscar "<texto>"`; al terminar, muévelas a «in qa» con nota del PR (o a done si ya estaban hechas).

## Qué NO hay que tocar
- Nada fuera de `toca:`. En paralelo puede correr «Arreglos 2.3 (1 de 3)» (Vaciar datos, avisos, Pagos que se repiten y las vistas de «Esto leí»): no toques esos archivos. Detrás va «Arreglos 2.3 (3 de 3)», que también edita `Localizable.strings` y espera a que cierres.
- No cambies cifras ni cálculos del Flujo de caja salvo lo que pide el punto 1.

## Cómo se sabe que está bien
- Pruebas unitarias verdes (fila no considerados, rótulo pasado/en curso, fuente de «Ver proyectado», paridad de consumidores actualizada).
- Capturas en el SE con texto al máximo de las cuatro pantallas del punto 4 y de los cuatro detalles de la build 7, antes y después.

## Cierre
- Capturas antes/después (SE con texto al máximo, Flujo de caja, Tendencias y los cuatro detalles) en un **artifact visual de Claude** enlazado en el cierre. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- Base 2.3, un solo PR, **sin firma de IA en commits ni PR** (el hook la rechaza), con auto-merge activado; cierra sin quedarte esperando: los conflictos los relanza el vigía.
- Lo vital, según el modo fijado al arrancar: en semiautónomo preguntas y esperas con la sesión viva; en nocturno dejas un checkpoint recuperable y una card «Espera decisión» para Jürgen, sin mergear ni subir lo incompleto. Lo menor, con la opción recomendada, en «Decidido sin consultar».
- Cierre autónomo con `/cerrar-total` cuando el trabajo esté completo y el modo lo permita, con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con su motivo o «Nada», y el link del artifact. `BLOQUEANTE:` solo si algo de verdad no puede seguir sin Jürgen. Español neutro latinoamericano.

## Paso 0 — decisiones (resueltas en semiautónomo, opción recomendada)

1. **Fila «no considerados» del mes en curso** → la cifra sigue siendo lo real y debajo «Faltan S/ X» cuando falta algo (lo real + lo que falta = el total de la sección). Vale para Ingresos y Gastos. Mes pasado: solo lo real; mes que viene: lo esperado (sin cambios).
2. **«Te faltó recibir»** → nuevo rótulo en pasado para ingresos por debajo en un mes cerrado (`CashFlowDetailLineRow.incomeLabel`, gemelo de `expenseLabel`). `cashFlowPlan.cellDetailPendingIncome` no tiene ningún uso en el código: no se toca.
3. **Rótulo de «Ver proyectado»** → dos fuentes nuevas en `ProjectedFlowCalculator.Source`: `.detectedIncome` («Estimado con tus pagos planificados y tus ingresos fijos») y `.rhythmAndDetectedIncome` («Estimado con tu ritmo de gasto y tus ingresos fijos», solo en el saldo). Con plan manda el plan, como antes.
4. **Texto al máximo** → a tamaños de accesibilidad: total de sección y de categoría bajan a su línea; la cifra de «Ver proyectado» baja bajo su rótulo; en la hoja de detalle de línea la forma apilada ya no fija el ancho (era lo que la sacaba de pantalla); las etiquetas de la gráfica de Tendencias se topan al tamaño por defecto (el eje mide sus marcas a ese tamaño; `TrendChartView` queda fuera de `toca:`).
5. **Detalles de la build 7** → (2) Editar cuenta usa el formato de moneda de la app; (4) espacio duro entre «S/» y la cifra en el día más caro. (1) «Presupuestos» con guion vive en `PanelSmallWidgetHeader.swift` y (3) «En favoritos» se decide en `NewTransactionView.swift`: fuera de `toca:`, se anotan como saltados.
6. Sin cambios de esquema. Evidencia en el simulador (iPhone SE, texto al máximo), sin iPhone físico.
