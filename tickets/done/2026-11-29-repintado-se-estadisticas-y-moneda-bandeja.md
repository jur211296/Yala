---
id: 2026-11-29-repintado-se-estadisticas-y-moneda-bandeja
status: done
priority: medium
area: "nuevo-registro, estadísticas, bandeja"
created: 2026-11-29
updated: 2026-11-29
source: "encargo «Repintado SE, Estadísticas y moneda en la Bandeja» (29-nov-2026): pendientes de Compartido estándar, Estadísticas fluidez, Bandeja casar con planificados y Robustez de avisos y correo"
---

# Nuevo registro quieto en el SE, dos ⌫ que cuentan, Estadísticas sin recálculos de más y otra moneda en la Bandeja

## Qué se pide

1. En el iPhone SE, Nuevo registro con el teclado abierto se repinta sin parar (81 fotogramas en 8 s).
2. Dos ⌫ rápidos sobre «1,049,500» a veces dejan «104,950» en vez de «10,495». Diagnóstico previo:
   [`2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md`](2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md)
   (llega a `2.3` con el PR de «Robustez de avisos y correo»).
3. Estadísticas podría recalcular de más con la sincronización: medir primero.
4. Un cargo en otra moneda en la Bandeja no se une ni se pregunta.

## Decisiones

Paso 0 en el encargo (`encargos/lanzados/2026-11-29-repintado-se-estadisticas-y-moneda-bandeja.md`).

## Medidas (29-nov-2026, Mini, simuladores iPhone SE 3.ª gen. y iPhone 17 Pro, iOS 27.2, Yala Dev)

### 1 · Nuevo registro con el teclado en el SE — no había bucle de repintado

- **Fotogramas** (`simctl io recordVideo`, que solo escribe un fotograma cuando cambia la pantalla; 8 s quietos):
  con el monto vacío, **1**; con «84» escrito, **82**. Los 82 vienen en tandas de 5 fotogramas a ~38 ms y pausas de
  0,2 y 0,5 s (ciclo de 1 s), y el único píxel que cambia entre fotogramas es el del **cursor del sistema**, que
  parpadea con un fundido (recortes comparados). No es la app.
- **Repintados del formulario** (`Self._printChanges()` en el `body` de `NewTransactionView` y sondas en sus tres
  `onGeometryChange`): **0 en 8 s** con el teclado abierto y quieto. Solo 3 al abrir el formulario.
- **Pruebas de interfaz en el SE**: `NuevoRegistroQuietoSEUITests` (nueva) cronometra cada paso con el teclado abierto:
  ninguno pasa de **1,1 s** (la prueba entera, 15-19 s). La prueba que el
  PR de Compartido estándar midió en 876 s (`CompartidoEstandarUITests.test_nuevoRegistro_compartido_persona_…`) pasa
  hoy en el SE en **43 s**.
- Conclusión: con la base de hoy no hay nada que cortar; sin cambio de código. La prueba nueva queda como red (cada
  paso por debajo de 20 s).

### 2 · Dos ⌫ rápidos — medido; sin arreglo en este PR

- Reproducido en el 17 Pro en la primera vuelta (`104,950` en vez de `10,495`); en el SE pasó 20/20 con el mismo
  código: depende del tiempo. Sondas en el `onChange` del monto: tras el primer ⌫ el formulario reescribe el monto y
  SwiftUI lo empuja al campo **14 ms** después; el segundo ⌫ que cae en ese hueco **no llega al binding** (ningún
  cambio suyo en la traza). No era el cálculo del cursor.
- Dos arreglos probados en SwiftUI, los dos descartados por sus pruebas:
  1. Reformatear en el setter del binding (sin hueco): el campo no recibe el texto transformado y se queda con el crudo;
     tecleando «1049500» quedaba «049» y una prueba de favoritos (`FavoritesAlRegistrar23UITests.test_f1_…`) cayó.
  2. Reformatear con el cambio entre el valor anterior y el nuevo y no fijar el cursor cuando queda al final: el campo
     conserva la posición vieja y los dígitos caen en medio («1,045,009»).
- El código del monto queda **como estaba** (nada a medias). El arreglo de raíz es un `UITextField` que formatee en
  `shouldChangeCharactersIn`, en el mismo toque: cambia la pieza del monto entera (fuente que se ajusta, color, «0.00»
  de ejemplo, foco, selección de los favoritos), así que va como decisión aparte. El diagnóstico sigue abierto en
  [`2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md`](2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md),
  con su prueba de interfaz; la lección, en `.claude/rules/swiftui-ds.md`.

### 3 · Estadísticas y los guardados de la nube

- iPhone 14 ocupado (lo espejaba otra app por Wi-Fi): medido en el simulador SE, alternando Resumen y Distribución
  cada 20 s, con sondas en la pasada del contenedor y en Distribución, y un guardado «de la nube» cada 20 s que solo
  escribe un comercio aprendido (`MerchantMemory`).
- **Sin guardados**: 0 de 2 vueltas recalculan. **Con guardados**: 4 de 4 vueltas recargan y recalculan la pasada
  entera, con `dataGeneration` sin moverse (los datos no cambiaron). Distribución usa su memoria en las dos: la
  memoria de las páginas (`StatisticsPageMemory`) no contaba guardados; lo que los contaba era la firma de ENTRADA del
  contenedor (`StatisticsCalculationStamp.storeSaves`, `StoreSaveCounter`: cualquier `ModelContext.didSave`).
- Con la nube activa el motor solo guarda cuando aplica algo (ciclo de 60 s; una página vacía no guarda), así que en
  un teléfono quieto pasa poco; pero cualquier guardado de lo que Estadísticas no lee (la Bandeja, comercios, el
  estado del motor) disparaba la recarga.
- Arreglo (opción A, autorizado tocar una línea de `DetailContainerView.swift`): la firma cuenta
  `StatisticsDataSaveCounter`, que ignora los guardados que SOLO tocan modelos que Estadísticas no lee; un modelo
  nuevo o un aviso ilegible cuentan. **Después** (misma medida, 5 guardados en 2 min): **0 de 4** vueltas recalculan;
  solo la primera entrada calcula. Prueba: `EstadisticasGuardadosQueLeeTests`.

### 4 · Cargo en otra moneda en la Bandeja

- Medido en el código: ningún llamador del emparejador le pasaba tasas (unir al llegar, «¿Es el mismo gasto?», los
  planificados al llegar y sus preguntas). Un cargo en otra moneda ni se unía ni se preguntaba.
- Ahora se convierte con la tasa del día del cargo (`CurrencyConverter.convertChecked`). **Opción A de Jürgen (29-nov
  18:05):** se une solo con la tasa exacta de ese día, ±1 % y cuenta, hora y comercio casando; hasta ±4 %, o con tasa
  aproximada, pregunta. Los planificados en otra moneda siguen como mucho en pregunta (regla del lote 4).
- Prueba: `BandejaOtraMonedaTests` (USD contra PEN: casa, borde del 1 %, duda, tasa aproximada, otro día, otro
  comercio, no casa, sin tasas, al revés, la lista y los planificados, más el cableado).
