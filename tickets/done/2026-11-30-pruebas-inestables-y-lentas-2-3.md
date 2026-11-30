---
id: 2026-11-30-pruebas-inestables-y-lentas-2-3
status: done
priority: high
area: pruebas
created: 2026-11-30
updated: 2026-11-30
card: tablero-pruebas-de-2-3-estables-y-rapidas-eco-de-ucyw
---
# Pruebas de 2.3 estables y rápidas: eco de Grupos, Dividir una boleta, pagos, dólares y memoria del Panel

Lote de pruebas inestables y lentas de 2.3 (encargo del 30-nov, Max, simulador iPhone 17 Pro, iOS 27.2, Yala Dev).
Decisiones en el Paso 0 del encargo (`encargos/lanzados/2026-11-30-pruebas-inestables-y-lentas-2-3.md`).

## 1 · Eco de Grupos inestable (`EcoDeGruposTests`)

- **Causa (medida):** para reconocer el eco de un gasto propio, `GroupPageEchoTally.millis` sumaba 10 µs antes de
  truncar al milisegundo; el teléfono sube la fecha truncada sin ese margen. Una hora local en el último 1 % de su
  milisegundo se leía «cambiada»: el eco recalculaba la app y se volvía a puentear. Medido: 19.923 de 2.000.000 horas
  al azar. Le pasa también a usuarios reales (un recálculo de más), no solo a la prueba, que usaba la hora del reloj.
- **Arreglo (con permiso de Jürgen):** `millis` trunca como al subir y solo toma el milisegundo siguiente si la fecha es
  exactamente la que produce bajarlo (la coma flotante deja por debajo ~4 % de las fechas de 1975-2000 y 2035-2045).
  La prueba fija su hora (`fixedInstant`) y gana dos casos: el eco en el borde del milisegundo (4 fracciones) y
  `millis` en las dos direcciones con control.
- **Verificado:** 6 de 6 corridas seguidas en verde. Mutante (cálculo viejo): las dos pruebas nuevas en rojo.

## 2 · Dividir una boleta cuenta 2 tarjetas (`test_groups_equalSplit_noNewGroup`)

- El rojo de la nocturna del 30-nov (`XCTAssertEqual failed: ("2") is not equal to ("1")`, línea 194) era la versión
  anterior al conteo asentado (`settledCount`) del PR de «≈ en el Resumen». Con la base de hoy: 5 de 5 en verde.
- Ya con el conteo asentado volvió a caer una vez en una tanda larga (ticket
  `2026-11-30-dividir-boleta-conteo-de-grupos-inestable-en-tanda`): la hoja seguía cerrándose cuando se contó. **Causa
  probable, la del punto 3**: sin reposo, XCUITest deja de esperar al cierre de la hoja a los 60 s y sigue con la hoja
  aún en el árbol. Con la sonda arreglada la app reposa y la espera de XCUITest cubre el cierre. Inferido, no medido
  con el rojo delante: en esta sesión no se reprodujo ni antes del arreglo.

## 3 · Reparto por líneas colgado y «Dividir una boleta» lenta

- **Causa (medida con una sonda temporal, no commiteada):** la sonda de pruebas `DividirBoletaRenderProbeView` (solo
  DEBUG, con `-uitest-receipt-split`) se repintaba cada 0,5 s con un `TimelineView`. En la revisión la app nunca llegaba
  a reposo y cada toque de XCUITest esperaba 60 s («App animations complete notification not received»).
- **Arreglo (con permiso de Jürgen):** la sonda es una vista de UIKit que devuelve el recuento en su
  `accessibilityValue` al consultarla, sin repintar. `DividirBoletaPersonalizadoYVozUITests`, que la lee, sigue en verde.
- **Antes y después (tramo de la revisión, de «Repartir» a «Ver cuánto le toca»):** más de 244 s sin terminar → 5,7 s.
  Casos: por igual >270 s (cortado) → 41-42 s; por líneas no llegaba → 60-61 s. 5 de 5 seguidas, los dos casos.

## 4 · Dos pruebas muy lentas (etiquetas ~12,5 min, editor de pagos ~390 s)

- Última corrida completa del CI de 2.3 (https://github.com/jur211296/Yala/actions/runs/46347355757): la más lenta de
  la suite es la del editor de pagos, `TransactionFormDecided02UITests.test_recurring_moreOptions_opensTheFullEditorWithTheDescriptionAsName`,
  423 s. Ninguna de etiquetas pasa de 95 s (`test_newTag_withOnlyAName_isCreatedAndPut`, 58 s); la de 12,5 min no
  aparece ni en el CI ni en los transcripts de las sesiones del 28 al 30-nov (Max y Mini).
- En local, con la base de hoy: el editor de pagos pasa en **33 s** (423 s en el CI), sin ninguna espera de reposo
  vencida. Sin cambio: no hay causa viva que arreglar. Si la nocturna vuelve a darle minutos, el sitio donde mirar es el
  log de su tanda (`App animations complete notification not received`).

## 5 · La cuenta en dólares tarda 506 s (`test_dollarAccount_showsTheEquivalenceAndTheRate`)

- En local, con la base de hoy: **29 s** (506 s en local el 29-nov; 46 s en el CI de esta mañana). Sin esperas de
  reposo vencidas. El repintado del SE (81 fotogramas) ya lo midió la sesión del 29-nov: es el cursor del sistema, no
  la app (`tickets/done/2026-11-29-repintado-se-estadisticas-y-moneda-bandeja.md`). Sin cambio.

## Añadido 11:05 · Memoria del Panel en rojo en 2.3 (`MemoriaPorCicloTests`)

- **Diagnóstico (medido):** inestable, no fuga. En el CI cayó 5 veces en 23 corridas del 29 al 30-nov (Panel y
  Spotlight), casi siempre rescatada al repetirla; en el rojo del run 46439848241 cayó también repetida sola. La huella
  del proceso la mueve lo que hace la app anfitriona al arrancar y lo que dejan otras suites. En local, sin fuga: ±1 MiB
  por intento; el control crece ~26 MiB.
- **Arreglo:** la medición se repite hasta 3 intentos y vale el primero que cumple. Una fuga real crece en cada intento
  y no cumple ninguno: mutante con un contexto retenido por recarga del Panel → rojo en los 3 intentos (+32 MiB cada
  uno). 3 de 3 en verde.
- **2.3 en verde:** tras el merge del PR de «≈ en el Resumen», las tres tandas de unit tests pasaron sin rescates
  (https://github.com/jur211296/Yala/actions/runs/46497011416).

## Pruebas

- `EcoDeGruposTests` 6/6 · `MemoriaPorCicloTests` 3/3 · `DividirBoletaSinGrupoUITests` 5/5 (2 casos) ·
  `DividirBoletaPersonalizadoYVozUITests.test_reviewScroll…` ✓ · dólares ✓ 29 s · editor de pagos ✓ 33 s.
- `YalaTests` entero y la interfaz de lo tocado: en el gate (ver el PR).

## Encontrado

- Un indicador de «tirar para recargar» (`_UIRefreshControlModernReplicatorView`) anima sin parar desde el arranque
  con `-uitest-seed grupos` (lo vio la sonda en todas las muestras). No impidió el reposo; no se tocó.
