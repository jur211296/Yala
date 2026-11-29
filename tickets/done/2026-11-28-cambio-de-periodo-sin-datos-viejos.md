---
id: 2026-11-28-cambio-de-periodo-sin-datos-viejos
status: done
priority: medium
area: "statistics-insights, scheduled-payments, transactions-new, panel-hero"
created: 2026-11-28
updated: 2026-11-29
source: "encargo del 28-nov (Jürgen, 17:58 Lima): hallazgos h-2d4c5be041, h-b044c6835a, h-2d97a57660, h-d65a308545, h-9106d52f6f y h-0e662c660c"
---

# Al cambiar de período, sin cifras viejas; saldo del Panel con guardados seguidos; decimales de Pagos planificados; Nuevo registro quieto

Cada punto se midió primero en `origin/2.3` (a0cb289a9).

## 1. Cambio de período en Estadísticas › Resumen — arreglado

**Qué pasaba.** El PR del barrido de la build 8 (#1167) ya ponía en esqueleto el hero de Estadísticas (cifra, ingreso y
gasto) mientras se calcula el período nuevo. La franja «Tu salud financiera» de Resumen no: tras tocar «‹», bajo «Mes
pasado» seguía la nota de este mes (91, «Lo que más la baja: Compromisos») hasta que terminaba la pasada. Medido en el
simulador con la pasada retrasada 4 s (`-uitest-stats-calculation-delay-seconds`).

**Qué cambió.** `ResumenSaludFranja` lee la misma señal que el hero (`statsHeroFiguresPending`, la pone
`DetailContainerView` con `StatsHeroPendingLogic`): mientras la nota es de otro período sale en esqueleto, no se puede
tocar (abriría el desglose viejo), el anillo y las barras salen vacíos (el esqueleto tapa los textos, no las formas: con
el relleno de antes se adivinaba el 91) y VoiceOver oye «Tu salud financiera, Cargando» en vez de la nota de antes. Todo con
modificadores fijos de valor condicional; la hoja del desglose cuelga fuera del esqueleto.

`FinancialScoreCompactCard` es la tarjeta del Panel, no la de Resumen: no se tocó.

**Pruebas.** `YalaTests/CambioDePeriodoSinDatosViejos/` (`FranjaSaludSinNotaViejaTests`: cableado, anillo y barras vacíos, hoja
fuera del esqueleto, la señal llega a todas las páginas) y `YalaUITests/CambioDePeriodoSinDatosViejos/FranjaSaludCambioDePeriodoUITests`
(cae en la base: «Tras cambiar de período, la franja no salió en espera»; pasa con el arreglo).

## 2. Saldo grande del Panel con guardados seguidos — ya estaba hecho

El mismo PR del barrido (#1167) hizo que el saldo saliera en cuanto está calculado (`hasCalculatedBalance`,
`PanelHeroFigureLogic.showsHero`), sin esperar al pase por tramos del hero que cada guardado corta. Eficiencia 8 (#1212)
no lo cambió: `performCalculation` sigue levantando la marca al calcular el saldo. `SaldoPanelConGuardadosSeguidosTests`
(4.000 movimientos y un guardado cada 60 ms) pasa en `origin/2.3`. No se tocó nada. El import grande de la nube queda
**inferido**, sin medir con la nube.

## 3. Decimales de la cabecera de Pagos planificados — la cabecera era coherente; la causa está en las pruebas

**Medido.** La cifra («Te falta pagar») y «Pagaste X de Y» siguen las dos la preferencia «Decimales» de Personalización,
como todas las cifras grandes de la app (las filas fuerzan dos). En las capturas del PR #1157 el «después» salió con
«S/ 310» y «Pagaste S/ 0 de S/ 310» mientras las filas decían «S/ 90.00»: esa corrida tenía «Decimales» en 0.

**Por qué cambió la preferencia entre corridas.** `AppPreferencesTests.currencyCompact_parity` escribe
`decimalPlaces = 0` (y `currencyDisplayFormat = code`) en el `UserDefaults.standard` del simulador y no los restaura; las
unitarias y las de interfaz comparten ese almacén. `-uitest-reset` borra la clave del disco, pero el `AppPreferences` de
esa corrida ya la había cargado en el arranque (`AppBootstrapper.appPreferences` nace antes de
`applyUITestHooksEarly`): la primera corrida tras las unitarias pinta sin decimales y la siguiente, con ellos.

**Qué cambió.** Nada en la cabecera: no hace falta otra regla. Pruebas que lo fijan: `CabeceraPagosDecimalesTests` (la
cifra y la línea van por la preferencia sin forzar precisión; la misma preferencia da el mismo texto) y
`CabeceraPagosDecimalesUITests` (la cifra y la línea con los mismos decimales, al volver a pintarse y en oscuro).

**Pendiente, fuera de los archivos del encargo:** restaurar las dos claves en `AppPreferencesTests.currencyCompact_parity`
y recargar las preferencias tras el borrado de `-uitest-reset` en `AppBootstrapper.applyUITestHooksEarly`.

## 4. Nuevo registro con importe — ya no se reproduce

Medido con `NuevoRegistroQuietoUITests` en `origin/2.3`, tres recorridos: importe y cambio de tipo (realista), importe,
cuenta, categoría y «Guardar» (el del clip que midió los 60 s), e importe en dólares con el «≈ S/» animado. Ningún gesto
esperó más de 1,5 s la quietud de la app. El «≈ S/» anima con `.animation(_:value:)`, que termina. No se tocó
`NewTransactionView`.

Lo que cambió desde el 27-nov en ese formulario es solo el cursor del monto (pulido del 29-nov), sin animaciones. La
espera de 60 s del PR #1205 salió grabando vídeos, con el aviso del teclado «deslizar para escribir» de por medio (el
propio PR lo cerró a mano): inferido, sin medir, que esa espera era del sistema y no de la app.

La prueba de dividir una boleta desde Grupos (`DividirBoletaSinGrupoUITests.test_groups_equalSplit_noNewGroup`) tardó
**50 s**, no 16 min (su espera de quietud más larga, 2,6 s); cayó en su última aserción (contó 2 tarjetas de grupos donde esperaba 1),
en la lista de Grupos, que el encargo pide no tocar.

## Encontrado y no tocado

- En Resumen, bajo el período nuevo siguen un momento «Gastos hormiga» y «A este ritmo cierras el mes en S/ …» del
  período de antes (captura del lote). No eran parte del hallazgo; taparlos es decidir que toda la página de Resumen
  espera en esqueleto al cambiar de período.
