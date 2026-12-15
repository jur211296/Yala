---
id: 2026-12-12-mas-prueba-registros-debajo-de-panel
status: done
priority: low
area: "vista-mas-2-4, pruebas"
created: 2026-12-12
updated: 2026-12-14
source: "gate del encargo 2026-12-12-fondo-campos-tarjeta-yala (YAL-404) · card YAL-419 (https://linear.app/yala-pe/issue/YAL-419)"
---

# Prueba vieja de Más: espera Registros debajo de Panel y desde el rediseño van lado a lado

`YalaUITests/Flows/RecordsLote8UITests.swift` · `test_more_recordsCardSitsRightUnderPanel` falla en `origin/2.4`
con `XCTAssertGreaterThan failed: ("140.0") is not greater than ("140.0") - Registros va debajo de Panel.`

Causa medida: el rediseño de Más (opción B, commit «vista Más con la opción B — dos accesos grandes arriba», 11-dic)
pone Panel y Registros como las dos tarjetas grandes de arriba, lado a lado; con texto de accesibilidad, una por fila.
La prueba sigue afirmando el diseño anterior (Registros debajo de Panel).

Visto en el gate del fondo de los campos (centinela 0: corrida sola), que no toca Más.

## Qué hacer

Actualizar la aserción al diseño B: a tamaño normal, Registros a la derecha de Panel en la misma fila; con texto de
accesibilidad, debajo. Comprobar con un mutante que la prueba cae si Registros deja la fila de arriba.

## Cierre (2026-12-14)

Resuelto en el lote «Pruebas viejas en rojo de 2.4» (card YAL-413, ticket `2026-12-14-lote-pruebas-viejas-rojo-2-4`).
La prueba pasa a llamarse `test_more_recordsCardSitsRightOfPanelInTheTopRow` y afirma el diseño B: Panel y Registros
en la misma fila (mismo `minY` ±1), Registros a la derecha de Panel, las dos dentro de la ventana sin desplazar y
Grupos por debajo. Lanza con `-moreTopAccesses panel,records` para no depender de la configuración guardada. El caso
de texto de accesibilidad (una por fila) ya lo fija `VistaMasUITests.test_pasadaAX5`. Verde en local; con el mutante
«una por fila siempre» en `MoreView.dashboardContent`, cae.

