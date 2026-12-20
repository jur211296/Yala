Yala
# Lote nocturno 2.4: planificados con inicio futuro, ×100 al editar saldo y borradores, y curva proyectada de ventas en cuotas
---
escrito: 2026-12-19
toca: Yala/Utils/ScheduledPaymentDateCalculator.swift, YalaTests/ScheduledPaymentDateCalculatorTests.swift, Yala/App/ViewModels/Accounts/AccountFormViewModel.swift, YalaTests/AccountFormViewModelTests.swift, Yala/App/ViewModels/NewTransactionViewModel.swift, YalaTests/NewTransactionViewModelTests.swift, Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, Yala/App/Logic/VentasEnCuotas24/VentasEnFlujo.swift, YalaTests/ProjectedFlowCalculatorTests.swift, tickets/done/2026-12-19-lote-nocturno-planificados-x100-curva-ventas.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Tanda nocturna sin choques del 19-dic-2026 sobre la rama `2.4`. Junta cuatro tareas chicas de precisión numérica y fechas de 2.4 que no requieren decisiones de producto ni de UI de Jürgen, no dependen de ningún PR abierto y tienen `toca:` completamente disjunto de las sesiones de Mascota (piezas 1, 3 y 4). No se toca `Yala.xcodeproj/project.pbxproj`.

Cards de Linear incluidas en este lote (ciérralas al terminar con `/cerrar-total`):
1. **YAL-401** — Planificados: un pago que empieza el mes que viene sale hoy como «Vence hoy» si cae el mismo día del mes (`Yala/Utils/ScheduledPaymentDateCalculator.swift`). En `applyPostFilters`, `filtered = filtered.filter { $0 >= startDay || $0 <= todayDay }` deja pasar hoy antes de `startDate` aunque nunca se haya procesado. Distinguir una fecha de hoy aún sin procesar (no debe salir antes de `startDate`) de una fecha ya procesada con movimiento enlazado (que sí debe seguir saliendo). Agregar pruebas unitarias con fecha fija en `YalaTests/ScheduledPaymentDateCalculatorTests.swift` cubriendo préstamo creado hoy con primera cuota el mes que viene y pago ya procesado.
2. **YAL-381** — Saldo inicial al editar una cuenta: posible ×100 con punto de miles (`Yala/App/ViewModels/Accounts/AccountFormViewModel.swift`, línea ~662). `balanceText` se rellena con `String(format: "%.2f", abs(existingInitial))` («1000.00») y luego se lee con `AmountInputHelper.parseDecimal(trimmed)` usando la región del teléfono: en `es-ES` o `pt-BR`, guardar «Cambiar saldo inicial» sin tocar puede multiplicar por 100. Medir primero con una prueba unitaria que reproduzca el caso con `Locale(identifier: "es_ES")` / `pt_BR`, corregir usando `MontoEditableLocal.texto` (la misma pieza dejada por el arreglo de cuotas), y fijarlo en `YalaTests/AccountFormViewModelTests.swift`.
3. **YAL-382** — Monto de un borrador al abrir Nuevo registro: posible ×100 con punto de miles (`Yala/App/ViewModels/NewTransactionViewModel.swift`, línea ~760). Al cargar un borrador se asigna `amountString = String(format: "%.2f", amountDouble)`. Medir primero si `NewTransactionViewModel` lee `amountString` con `AmountInputHelper.parseDecimal` bajo `es_ES` / `pt_BR` o si el teclado propio siempre escribe punto; si reproduce ×100, corregirlo con `MontoEditableLocal.texto` (o el formateo consistente con el lector de `NewTransactionViewModel`) y fijarlo en `YalaTests/NewTransactionViewModelTests.swift`. Si no reproduce el fallo, dejar la prueba que lo demuestra y documentar la medición en la nota de cierre.
4. **YAL-132** — La curva proyectada toma una venta en cuotas como ingreso mensual fijo (`Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift`). El Flujo de caja ya excluye las ventas en cuotas del bucle genérico de pagos planificados y las proyecta cuota a cuota con `VentasEnFlujo`, pero `ProjectedFlowBuilder` (usado por Panel, Estadísticas y widgets) aún toma el pago planificado con el saldo de la cuota en curso y proyecta ese monto en cada mes restante, además de tratar «Me están devolviendo» igual que un ingreso. Alinear `ProjectedFlowBuilder` con `VentasEnFlujo` (proyección cuota a cuota real tras cobros parciales, y respetando la distinción entre ingreso y «Me están devolviendo»), y fijarlo con pruebas unitarias en `YalaTests/ProjectedFlowCalculatorTests.swift`.

## Qué se pide
- Paso 0: revisa `git status`, la rama base `2.4` y los archivos exactos del `toca:`. No agregues archivos nuevos al proyecto de Xcode ni modifiques `Yala.xcodeproj/project.pbxproj`. No toques carpetas enteras de `Yala/`, `YalaTests/` ni `tickets/`.
- Resuelve las cuatro tareas en orden (YAL-401, YAL-381, YAL-382 y YAL-132), verificando cada una con pruebas unitarias filtradas que fallen antes del arreglo (o demuestren el comportamiento medido en YAL-382) y pasen después.
- Deja la nota de cierre del lote en `tickets/done/2026-12-19-lote-nocturno-planificados-x100-curva-ventas.md` con el resumen de cada arreglo y las corridas de prueba.

## Reglas operativas obligatorias
- **Tanda nocturna autónoma:** nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».
- **Compilación y pruebas:** compila una vez y corre los tests filtrados sin recompilar (`build-for-testing` + `test-without-building` / `qa/scripts/pruebas-rapidas.sh`).
- **Simuladores y seguridad del iPhone 14 / Yala Dev:** tienes permiso explícito para usar hasta un segundo simulador o el iPhone 14 de QA por DeviceMCP si hiciera falta (tope: 2 simuladores en la Max y 1 en la Mini). Si usas el iPhone 14 o Yala Dev, hazlo solo en modo prueba o con la cuenta de staging; nunca toques el dispositivo personal de Jürgen ni datos reales.
- **Sin firma de IA:** commits y PR van sin firma de IA (ni Co-Authored-By de IA); el hook la rechaza.
- **Auto-merge sin esperas:** sigue sobre la rama base `2.4` que haya, rebasa una sola vez antes de abrir el PR, deja el PR en auto-merge (`gh pr merge --auto`) y cierra apenas el PR quede abierto con el CI en marcha. Nunca esperes a que el CI termine ni a que entre otro PR.
- **Límite de compactaciones:** si la sesión pasa de 5 compactaciones, cierra con PR parcial limpio y deja un encargo de continuación listo.
- **Entregable visual y cierre:** termina con `/cerrar-total`, genera un **artifact visual de Claude** con el resumen del lote y sus verificaciones (nunca solo Markdown), y asegúrate de que el cierre incluya las secciones **«Saltado o asumido sin preguntar»**, **«Decidido sin consultar»** y **«Lección»**.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → cabe en un PR: 4 arreglos chicos, 9 ficheros del `toca:` + la nota. Sin continuación.

**D1 · YAL-401: cómo sabe el calculador que la fecha de hoy ya se procesó** → señal perezosa `hasLinkedTransactionOn` en `PaymentParams`, que el puente del modelo responde con un `fetchCount` de un movimiento enlazado en la misma ventana que `processDuePayments` (día −1 a +2). Solo se consulta para HOY antes del inicio; las fechas pasadas siguen como hasta ahora.
Por qué: con los campos del modelo un pago creado hoy con inicio el mes que viene y uno procesado hoy por movimiento enlazado son idénticos. Alternativa descartada: escribir `lastPaidDate` en el avance por movimiento enlazado (está fuera del `toca:` y no arregla los datos ya guardados).

**D2 · YAL-381 / YAL-382: dónde vive la región** → una propiedad `locale`/`amountLocale` (por defecto `.current`) en cada ViewModel, usada al rellenar con `MontoEditableLocal.texto` y al leer con `parseDecimal`. Así la prueba fija `es_ES`/`pt_BR` sin tocar la región del simulador.

**D3 · YAL-382: ¿reproduce?** → sí, por lectura: el prefill del borrador del chat escribía «12.50» y `amount` lo lee con la región; en `es_ES` da 1250. Se arregla y se fija.

**D4 · YAL-132: «Me están devolviendo» sin tocar consumidores fuera del `toca:`** → `Result.flows` sigue siendo el flujo del saldo (la devolución entra a la cuenta, como en el Flujo de caja); `Result.repaymentIncome` guarda lo que es devolución y `flows(for: .income)` lo resta. `chartProjection` (Panel y Estadísticas) usa `flows(for:)`. `MonthEndBalanceLogic` y el widget leen `flows` y son saldo: no cambian.
Alternativa descartada: un tercer campo en `DayFlow` (está en `ProjectedFlowCalculator`, fuera del `toca:`).

**D5 · YAL-132: filtros y ventas** → las cuotas respetan el filtro de pagos (cuenta, categoría, subcategoría), como el resto de pagos planificados de la curva.
