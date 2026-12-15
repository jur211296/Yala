---
id: 2026-12-14-lote-pruebas-viejas-rojo-2-4
status: done
priority: medium
area: "pruebas, qa"
created: 2026-12-14
updated: 2026-12-14
card: YAL-413
source: "tanda nocturna del 14-dic · encargo «Pruebas viejas en rojo de 2.4» (cubre YAL-383, YAL-414, YAL-419, YAL-418, YAL-416, YAL-425 y YAL-52)"
---

# Pruebas viejas en rojo de 2.4: Más, Tendencias «Mes pasado», banco de widgets, «Guardar» de Apple Pay y arranque del Panel

Cinco pruebas que caían en 2.4 sin que la app estuviera rota. Ninguna cambia lo que ve quien usa Yala. Medido en la
Mini, simulador propio (iOS 27.2, Debug-Dev), sobre `origin/2.4` en `d87b6c02c1`.

## Los cinco casos

### 1 · Más: Registros a la derecha de Panel (YAL-413, YAL-383, YAL-414, YAL-419)

- **Antes:** `RecordsLote8UITests.test_more_recordsCardSitsRightUnderPanel` caía siempre: `140.0 is not greater than
  140.0`. Pedía Registros debajo de Panel, y la opción B de Más (11-dic) los pone lado a lado.
- **Ahora:** `test_more_recordsCardSitsRightOfPanelInTheTopRow`. Lanza con `-moreTopAccesses panel,records` y afirma que
  las dos tarjetas están dentro de la ventana sin desplazar, en la misma fila (`minY` ±1), Registros a la derecha de Panel
  y Grupos por debajo. El caso de texto de accesibilidad (una por fila) ya lo fija `VistaMasUITests.test_pasadaAX5`, así
  que no se duplica. `VistaMasUITests` no se retira: cubre lado a lado y AX5, pero no el orden ni «sin desplazar».
- **Mutante:** `MoreView.dashboardContent` con la rama de una por fila siempre → cae (`262.3 ≠ 140.0 ±1`).

### 2 · Tendencias «Mes pasado» con su frase de Comparativa (YAL-418)

- **Antes:** la prueba dependía de que el saldo de la semilla `realista` cambiara más de un 5 % entre los dos meses. El
  12-dic cambió un 3,7 % y `TrendInsightLogic.bullets` calla la comparación estable cuando hay racha de tendencia: caía
  según el día. Hoy (14-dic) pasaba.
- **Ahora:** la prueba lanza con `-uitest-seed-comparativa-mes-pasado`, un seam nuevo que siembra un ingreso de
  150.000 («PRUEBA-Ingreso extraordinario») el día 10 del mes pasado. El saldo de cierre de «Mes pasado» sube muy por
  encima del 5 % frente al anterior, sea el día que sea.
- **Mutante:** `TrendInsightLogic.bullets` añadiendo la comparación solo si es estable → cae («Falta el bullet de
  Comparativa en «Mes pasado»»).

### 3 · Banco de capturas de widgets (YAL-416)

- **Antes:** `render.sh build` salía con exit 65: `prepare-sources.sh` copiaba `YalaWidgets/` entero, con
  `LiveActivities24/`, y sus tipos (`TarjetaVivaEstado`, `TarjetaPagoAtributos`, `TarjetaVivaTramo`) viven fuera de lo
  que se copia.
- **Ahora:** `prepare-sources.sh` poda `./LiveActivities24` en el `find`. `render.sh build` compila sin pasos a mano
  (exit 0, 42 ficheros, `WidgetRender.app`). De paso, dos valores por defecto que tampoco funcionaban en la Mini:
  el simulador era un UDID fijo que no existe (ahora elige un iPhone 17 Pro por tipo de dispositivo) y el DerivedData
  apuntaba a ExtDev (ahora `qa/widget-render/build/`, ignorado por git). `YalaWidgets/` no se tocó.

### 4 · Apple Pay «Guardar» desde la tarjeta (YAL-425)

- **Antes:** 3 corridas tras un calentamiento: cayó la primera, pasaron dos. El vídeo del `.xcresult` de la que cayó
  enseña la Bandeja SIN el gasto. Seis lanzamientos a mano con los mismos argumentos dejaron el borrador `approved` 6 de
  6 (consultado en `ZINBOXDRAFT.ZSTATUSRAW` del almacén de UI test).
- **Causa:** la prueba, no la app. Buscaba cualquier etiqueta con «PRUEBA-Tambo», y con la Bandeja abierta como hoja
  la vista de fondo sigue en el árbol: casaba con el registro ya guardado en «Últimos registros» del Panel.
- **Ahora:** busca la fila de la Bandeja por su identificador (`inbox_draft_row_PRUEBA-Tambo`) y espera antes a que la
  Bandeja pinte sus filas (la semilla deja otras dos). 3 de 3 «Guardar» y 3 de 3 «Deshacer» en verde. Sin ticket nuevo
  ni cuarentena.
- **Mutante:** `LiveActivities24ApplePay.guardar` con la aprobación forzada a `false` → cae («el gasto seguía en la
  Bandeja»).

### 5 · El empujón del fin de arranque (YAL-52)

- **Antes:** `panelCargado_elEmpujonNoRecalcula` esperaba con relojes fijos (300, 250 y 400 ms), y en la nocturna del
  6-dic salió rescatada al repetirla.
- **Ahora:** espera a condiciones con tope (`EsperaConTope.hasta`, molde del PR #1365): el aviso de cambio del almacén
  tras guardar, y el Panel asentado (cálculos ≥ ventanas abiertas y nada cargando). Afirma además que el empujón no abre
  ventana nueva. Los ayudantes `makePanel` y `settle` sirven a las otras pruebas del fichero, que también dejan de
  esperar a reloj. 7 de 7 en verde.
- **Mutante:** `PanelViewModel.dataVersionDidChange` que recarga y recalcula siempre → cae en sus tres `#expect`
  (también cae `aMitadDeLaCarga`, que el mutante rompe igual). Discrimina.

## Fuera del `toca`

- `Yala/Seed/DevSeedComparativaMesPasado.swift` (nuevo) y `Yala/App/AppBootstrapper.swift` (+4 líneas, dentro de
  `#if DEBUG`): el seam del caso 2. Solo actúa con `-uitest` y su argumento.
- `qa/coverage/trends-insight-card.json`: el seed nuevo entra en sus `codeGlobs` (regla anti-drift del índice).
- `qa/cuarentena.json` no se tocó: YAL-425 era de la prueba.

## Saltado o asumido sin preguntar

- El iPhone 14 no se usó: nada del lote pedía teléfono.
- No había ningún simulador «iPhone 17 Pro» en la Mini: creé uno propio para la sesión (`Yala-lote-pruebas-viejas`,
  iOS 27.2), borrado al cerrar.

## Decidido sin consultar

- Ampliar el toca con el seed y las 4 líneas de `AppBootstrapper` (lo autorizaba el punto 2) y con el JSON de cobertura.
- Renombrar la prueba de Más: el nombre viejo afirmaba el diseño anterior.
- Cambiar `makePanel` y `settle` para todo el fichero del empujón, no solo para la prueba pedida.
- Que `render.sh` resuelva solo simulador y DerivedData.
- Correr el `/gate` completo aunque el presupuesto de pruebas de interfaz (30 min) se pasara: es la red del propio
  encargo, no una prueba extra.

## Encontrado

- Siguen dos esperas a reloj (250 y 500 ms) en `aMitadDeLaCarga`, en el mismo fichero del empujón; fuera del encargo.
  Ticket: `tickets/backlog/2026-12-14-empujon-a-mitad-de-la-carga-espera-a-reloj.md`.

## Lección

Con una hoja presentada, la vista de fondo sigue entera en el árbol de accesibilidad: una prueba que busca un texto
(«PRUEBA-Tambo») para afirmar que algo YA NO está casa con la copia del fondo y cae a ratos, según tarde la hoja. Para
una ausencia, busca el identificador de la fila de la propia hoja y espera antes a que la hoja pinte sus filas.
