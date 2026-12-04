# Auditoría 2.4 del modo «Solo gastos»

Fecha: 2026-12-02 · Base: `2.3` (merge del PR de la 2.3 build 16) · Simulador iPhone 17 Pro, iOS 27.2, Yala Dev.

Datos: semilla `grupos` (cuentas, presupuestos, planificados, borradores, grupos e ingresos) con `-uitest-expenses-only`;
semilla `sin-registros` para los estados vacíos. Parte de la auditoría de 2.2 (card «Auditoría del modo Solo gastos: qué
enseña y qué esconde cada pantalla», PR #641), que dejó resueltos los heros con cifra, los filtros fantasma del contador,
el widget de flujo y la Comparativa.

**El contrato contra el que se mide** es el texto de Ajustes › Cómo usas Yala: «Oculta ingresos, transferencias y saldos
en toda la app. Tus datos no se borran.»

Capturas: `capturas/` (31). Artifact con galería y selector por lote: ver el PR.

## Veredicto

18 hallazgos: **5 rompen** el contrato, **7 confunden**, **6 cosméticos**. Cinco lotes de 3 a 4 (abajo).

Lo que está bien y no se toca: hero y tarjetas del Panel («Gastado»), Presupuestos, Bandeja y su editor, Nuevo gasto,
Favoritos, Comparativa, lista de Cuentas en Ajustes, Resumen › Tus cifras, Distribución › Detalle, calendario de
Registros, Más (sin Flujo de caja), asistente de pago planificado.

## Corrección de Jürgen sobre el hero de Estadísticas (08:55)

No sale vacío siempre: **solo cuando el período no tiene gastos**. Medido así en las cuatro vistas:

| Vista | Con gastos («Este mes») | Sin gastos («Año pasado» o semilla vacía) |
|---|---|---|
| Resumen | «Gastos del período» S/ 424 | Solo la píldora del período |
| Tendencias | Igual | Solo la píldora |
| Distribución | Igual | Solo la píldora |
| Registros | Igual | Solo la píldora |
| Panel (contraste) | S/ 1,694 | «Gastos del período» **S/ 0.00** |

**Causa** (medido en código): `StatsHeroView.swift:155`, `:170` y `:182` pintan rótulo, cifra y detalle solo si hay
cifra, y `displayedFigure` (`:210-211`) devuelve `sideFigure` cuando el rótulo no es «Tu dinero hoy». En «Solo gastos» el
rótulo siempre es «Gastos del período» (`StatsHeroCaptionLogic.swift`), y cada pestaña pasa `nil` sin registros:
`InsightsTabView.swift:222` (`transactionCount > 0`), `TrendsTabView.swift:258/262`, `CategoriesTabView.swift:371/382`
(`totalAmount > 0`), `RecordsTabView.swift:331/339`. Fuera del modo no pasa porque la cifra es «Tu dinero hoy», que sale
de las cuentas.

**Arreglo en un sitio**: en `StatsHeroView`, con el modo activo y sin cifra, pintar el rótulo «Gastos del período» y en
lugar de la cifra el estado sin gastos. `isClosed` (`:150`) ya dice si el período terminó.

**Texto propuesto**: período en curso, **«Sin gastos aún»** (la propuesta de Jürgen); período cerrado, **«Sin gastos en
este período»** («aún» no cabe en «Año pasado»). El cuerpo de Resumen dice hoy «Sin datos aún · Registra gastos para ver
tus observaciones» también en un período pasado: mismo cambio de «aún».

## «Gastado hasta hoy» en Editar cuenta (punto 4 del encargo)

Hoy, con el modo activo, Editar cuenta cae al **editor viejo** de saldo: `AccountFormView.swift:225` apaga el editor
nuevo (`editsTodayBalance = !isExpensesOnlyMode`) y `:399-406` pinta `adjustmentSection` (`:697`, «Ajuste · Ajustar por
registro / Cambiar saldo inicial») y `balanceSection` (`:753`, «Nuevo saldo», «Signo Positivo/Negativo»). Además
`countsInMoneyToggle` (`:1137`, «Sumar en «Tu dinero hoy»») no mira el modo.

**El ajuste de saldo no tiene sentido en el modo** (medido): el registro de ajuste lleva `balanceAdjustmentType` y
Estadísticas lo salta (`StatisticsViewModel.swift:709`, `:914`), así que corregir el saldo no cambia nada que la persona
vea. Solo mueve un saldo oculto.

**Propuesta recomendada**: la sección «Ajuste» y «Nuevo saldo» se sustituyen por una de solo lectura:

- Rótulo **«Gastado hasta hoy»**, cifra: todo lo gastado en esta cuenta desde su primer registro hasta hoy.
- Debajo, en pequeño: «Desde el 25 nov 2026 · Este mes: S/ 424».
- Si a la persona le faltan gastos, un botón **«Agregar un gasto que faltó»** que abre Nuevo gasto con la cuenta puesta
  (es lo que «Ajustar por registro» intentaba resolver: «úsalo si se te olvidó registrar algunos gastos»).
- Fuera «Sumar en «Tu dinero hoy»» (no hay «Tu dinero hoy» en el modo). Se quedan «Excluir de las estadísticas»,
  «Archivar» y «Eliminar».

Alternativa B: mantener solo «Gastado este mes». Más simple, pero repite lo que ya dice la tarjeta del Panel.

## Hallazgos

Medido = visto en el simulador o leído en el código. Inferido = sin probar en pantalla.

### Rompen (5)

| # | Pantalla | Qué enseña de más | Dónde | Texto o cambio propuesto |
|---|---|---|---|---|
| R1 | Estadísticas › Distribución › Gráficas, «Flujo de dinero» | Sankey con Salario S/ 8,500, Freelance y «Diferencia» S/ 7,036 | `CategoriesTabView.swift:671` (sin el modo); `SankeyFlowCalculator` tampoco lo mira | Empezar en «Gastos» (sin columna de ingresos ni Diferencia), o no pintarlo en el modo |
| R2 | Estadísticas › Tendencias › «Tu mes en pocas palabras» | «Tus ingresos cubren el 2409 % de lo que llevas gastado: vas en positivo.» Sin ingresos: «registraste gastos, pero ningún ingreso» | `TrendInsightLogic.swift:150-160`, llamado en `TrendsTabView.swift:730` | Quitar la frase de cobertura en el modo |
| R3 | Editar cuenta | «Ajuste», «Ajustar por registro», «Nuevo saldo», «Signo Positivo/Negativo», «Sumar en «Tu dinero hoy»» | `AccountFormView.swift:225, 399-406, 697, 753, 1137` | «Gastado hasta hoy» (arriba) |
| R4 | Nueva cuenta (asistente, formulario y «Crea tu primera cuenta») | Paso 4 «¿Cuánto tienes hoy en esta cuenta?» con +/−; resumen «Saldo · Saldo de hoy»; formulario «Saldo inicial» con signo | `AsistenteCuentaLogica.swift:42` (siempre añade `.saldo`); `AccountFormView.swift:753` | Asistente de 4 pasos sin saldo; formulario sin «Saldo inicial» (la cuenta nace en 0) |
| R5 | Widget de inicio «Saldo» | «Lo que tienes en tus cuentas y su tendencia» | `YalaWidgets/Widgets/BalanceWidget.swift` (no mira el modo; `AccessoryWidgets` y `CashFlowWidget` sí) | En el modo, «Gastado» del período (como el de flujo desde 2.2), o fuera de la galería |

### Confunden (7)

| # | Pantalla | Qué pasa | Dónde | Propuesta |
|---|---|---|---|---|
| C1 | Estadísticas, las cuatro vistas | Hero vacío sin gastos en el período | Sección de arriba | «Sin gastos aún» / «Sin gastos en este período» |
| C2 | Registros (pestaña y Estadísticas) | Sin gastos: «No hay registros con estos filtros» + «Limpiar filtros», sin filtros puestos | `RecordsTabView.swift:777`; `FilterService.swift:110` cuenta como filtro el «Gasto» que fija el modo | Mensaje sin filtros: «Sin gastos en este período» |
| C3 | Tu salud financiera | «Pesa 32 % / 28 % / 20 %» suman 80 %; la nota real reparte 40/35/25 | `SaludFinancieraDetalleView.swift:265`; `FinancialScoreCalculator.swift:361-387` renormaliza | Enseñar el peso renormalizado |
| C4 | Hoja de la cuenta (Panel) | Tarjeta «Entradas y salidas» con una sola barra de Gastos pintada a ~20 % siendo el 100 % | `CashFlowWidget.swift:126` (título sin el modo); la barra, causa sin aislar | «Gasto por día» y barra entera |
| C5 | Estadísticas › Tendencias | Sección «Entradas y salidas» (Total · Por cuenta · Por moneda) | `CashFlowWidget.swift:126` | Mismo título que C4 |
| C6 | Yala IA | El contexto del chat manda ingresos, saldos y ahorro y no dice que la persona usa «Solo gastos» (solo los borradores lo miran) | `FullFinancialContextBuilder.swift` sin el flag; `ChatAssistantService.swift:334` | **Inferido**: decirle al modelo el modo y no mandar ingresos ni saldos |
| C7 | Grupos | Ningún fichero de Grupos consulta el modo; un cobro de liquidación crea un ingreso en la cuenta | `Views/Groups`, `Services/Group*` | **Inferido**: medir qué ve la persona tras cobrar una deuda |

### Cosméticos (6)

| # | Pantalla | Qué pasa | Propuesta |
|---|---|---|---|
| K1 | Detalle de cuenta, Registros (filas y total del día), Bandeja, Pagos planificados | Gastos con signo menos («S/ -42.50», «-S/ 150.00») | Sin signo en el modo: todo es gasto (el widget de flujo ya lo quitó en 2.2) |
| K2 | Pagos planificados | «Sin ingresos ni pagos pausados» bajo «Te falta pagar» (`ScheduledPaymentsListView.swift:214`) | «Sin pagos pausados» |
| K3 | Nueva cuenta, paso 2 | «Es la moneda en la que verás su saldo.» (`asistenteCuenta.currency.subtitle`) | «Es la moneda en la que anotas sus gastos.» |
| K4 | Panel › Tendencias | El «?» de la tarjeta «Gastos» se llama «Tendencia de saldo» para VoiceOver | «Tendencia de gastos» |
| K5 | Exportar | Saca 30 registros: incluye los ingresos que el modo oculta, sin decirlo | Dejarlo (es tu copia) y añadir «Incluye también los ingresos que no ves en Solo gastos» |
| K6 | Estadísticas sin datos | «Sin datos aún · Registra gastos…» en un período pasado | «Sin gastos en este período» |

## Lotes propuestos (uno por sesión)

| Lote | Qué entra | Gravedad |
|---|---|---|
| A · Cuentas sin saldos | R3 Editar cuenta → «Gastado hasta hoy» · R4 Nueva cuenta sin saldo · K3 texto de moneda · C4 hoja de la cuenta | 2 rompen |
| B · Estadísticas sin ingresos | R1 Sankey · R2 «Tu mes en pocas palabras» · C5 título de Tendencias · C2 filtros fantasma en Registros | 2 rompen |
| C · Estadísticas sin gastos | C1 hero «Sin gastos aún» · K6 cuerpo vacío · igualar el Panel (hoy dice S/ 0.00) | 1 confunde |
| D · Fuera de la pantalla | R5 widget «Saldo» · C6 Yala IA · C7 cobros de Grupos (medir y decidir) · K5 aviso de Exportar | 1 rompe |
| E · Pulido | K1 signo menos · K2 «Sin ingresos…» · C3 pesos de la salud · K4 nombre del «?» | cosmético |

Orden recomendado: A y B primero (rompen la promesa del modo), C después (lo que Jürgen vio), D y E cuando haya hueco.

## Fuera del recorrido

- Live Activities: Yala no tiene (ningún `ActivityKit`).
- Onboarding y Primeros pasos del modo: ya auditados y cerrados en 2.3 (tickets `solo-gastos-primeros-pasos`, card «Primeros
  pasos Solo gastos: el paso 1 se hace de cero»). El seam `-uitest-show-setup-deck` con `-uitest-skip-onboarding` no
  sacó el mazo, así que no se volvió a capturar; «Crea tu primera cuenta» sí, y lleva al asistente de R4.
- Notificaciones: el aviso de informe convierte ingreso y saldo en gasto (`ReportNotificationService.swift:87-90`); los
  recordatorios de pago y de tarjeta hablan de gastos. No se dispararon en el simulador.
- La captura de Editar cuenta que mandó Jürgen no está en la Max; se reprodujo igual (`capturas/06`).
