---
id: 2026-12-12-prueba-mas-registros-debajo-de-panel-vieja
status: done
priority: medium
area: qa
created: 2026-12-12
updated: 2026-12-14
source: Gate del encargo «Cuotas: la tarjeta en tres partes» (card YAL-397), 12-dic-2026, en la Max.
---
# Prueba de «Más»: espera Registros debajo de Panel, y la vista nueva los pone lado a lado

`YalaUITests/Flows/RecordsLote8UITests.swift:56`, `test_more_recordsCardSitsRightUnderPanel`, cae en `origin/2.4`:
`XCTAssertGreaterThan failed: ("140.0") is not greater than ("140.0") - Registros va debajo de Panel.`

Por qué: la vista Más con la opción B (commit «feat(mas): vista Más con la opción B — dos accesos grandes arriba y
secciones en filas») pone Panel y Registros como dos accesos grandes en la misma fila, así que tienen el mismo `minY`.
La prueba es anterior y sigue pidiendo uno debajo del otro. No lo toca el encargo de la tarjeta (su gate la corrió
porque `TransactionDetailSheet.swift` usa `CompraEnCuotasService`); el resto de sus casos pasan.

Qué hacer: decidir qué afirma la prueba con la opción B (por ejemplo, Registros a la derecha de Panel y los dos sin
desplazar) y reescribir esa aserción. Dueño: Frank. Si no entra pronto, a `qa/cuarentena.json` con fecha.

## Cierre (2026-12-14)

Resuelto en el lote «Pruebas viejas en rojo de 2.4» (card YAL-413, ticket `2026-12-14-lote-pruebas-viejas-rojo-2-4`).
La prueba pasa a llamarse `test_more_recordsCardSitsRightOfPanelInTheTopRow` y afirma el diseño B: Panel y Registros
en la misma fila (mismo `minY` ±1), Registros a la derecha de Panel, las dos dentro de la ventana sin desplazar y
Grupos por debajo. Lanza con `-moreTopAccesses panel,records` para no depender de la configuración guardada. El caso
de texto de accesibilidad (una por fila) ya lo fija `VistaMasUITests.test_pasadaAX5`. Verde en local; con el mutante
«una por fila siempre» en `MoreView.dashboardContent`, cae.

