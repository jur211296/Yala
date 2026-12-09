---
id: 2026-12-06-pruebas-de-interfaz-en-rojo-2-3-1
status: done
priority: medium
area: "tests, ci"
created: 2026-12-06
updated: 2026-12-07
owner: frank
card: tablero-pruebas-de-interfaz-en-rojo-en-2-3-1-7-d-ulg4
source: "encargo «Pruebas de interfaz en rojo en 2.3.1» (Jürgen, 6-dic: «Encolemos todo lo que se necesite para cerrar 2.3.1»)"
---

# Pruebas de interfaz en rojo en 2.3.1: cada caso, verde o en la cuarentena con su porqué

## De dónde se midió

- **Referencia**: corrida de UI del CI sobre `17e5f0c` (run 47475783671, 5-dic): tandas 3, 4, 5, 7, 9, 10 y 13 en rojo;
  1, 2, 6 y 14 con cuelgues rescatados al repetir.
- **Hoy**: corrida de UI del CI sobre `c2f11d70c` (run 47738920222, lanzada el 6-dic a las 21:56 de Lima), con el mismo
  código de producto que la base del lote (`2f962ff51`; después solo entraron docs y el número de build). Al cerrar el
  lote habían terminado las tandas 1 a 5; las 6 a 14 seguían en cola (cada tanda tardaba ~90 min en el runner).
- **Local**: la Max (iPhone 17 Pro, iOS 27.2, scheme `Yala Dev`), con el centinela del simulador en 0 en todas las
  corridas.

## Caso por caso

| Prueba | Antes | Hoy | Qué es | Qué se hizo |
|---|---|---|---|---|
| `UsageModeUITests` (dos casos) | Rojo 3/3 («el Panel no enseñó los registros sembrados») | Verde a la primera (CI, tanda 3) | Ya arreglado en la base | Nada; ticket y card a done |
| `CalendarioPagosOpcionAUITests` | Rojo 3/3 (falta la cápsula de vencidos) | Rojo en local | **Prueba**: la semilla paga los pagos de los últimos 7 días; del día 5 al ~10 no hay vencidos | Compara la cápsula con las celdas del calendario. Verde en local |
| `FlujoCambiarLimiteUITests.test_soloEsteMes_conCero` | Rojo 3/3 (en cuarentena) | 2 de 3 intentos rojos en el CI («2,200», «20») | **Prueba**: el campo reformatea con cada tecla y pierde ⌫ en ráfaga | Borra de una tecla en una. Verde en local; sigue en cuarentena hasta verla verde en el CI |
| `UXAudit22Lote04UITests.test_privateSignOut_…` | Rojo 3/3 | Rojo 3/3 (CI, tanda 4) | **Producto**: el recuento de cambios sin subir bloquea el hilo principal durante el cierre | Cuarentena; ticket `2026-12-07-cerrar-sesion-congela-yala-al-contar-los-cambios-sin-subir` |
| `SignOutProgressScreenUITests` | Rojo 3/3 | Pendiente en el CI; verde en local (91 s) | **Producto**, misma causa | Cuarentena, mismo ticket |
| `SessionExitsPerCellUITests` celda C (dos casos) | Rojo 3/3 («main thread busy for 30.0s») | Pendiente en el CI | **Producto**, misma causa | Cuarentena, mismo ticket |
| `AdaptiveNavigationUITests.test_panelHeader_…` | Rojo 3/3 | Rojo 3/3 (CI, tanda 5) | **Prueba**: compara con el «+» flotante, no con la cabecera | Fuera del alcance: cuarentena; ticket `2026-12-05-uitest-panel-header-…` con la causa |
| `GuiasSenalanBienUITests.test_avisoVivenEnMas_…` | Rojo 3/3 | Rojo en local | **Prueba**: el contenido no basta para encoger la barra | Fuera del alcance: cuarentena; ticket `2026-12-07-uitest-guia-viven-en-mas-no-encoge-la-barra` |
| `CursorDelMontoUITests` (tope del monto) | Rojo 3/3 («No apareció Nuevo presupuesto») | Verde en local | Ya arreglado en la base (`budgets_create_fab` → `budgets_create_button`, 5-dic) | Nada |
| `AccountCardPickersUITests.test_budgetOnTheCard_…` | Rojo 3/3 | Verde en local | Ya arreglado en la base, misma causa | Nada |
| `PulidoTextoGrandeLimpiezaOtraMoneda23UITests.test_4_…` | Rojo 3/3 | Verde en local | Ya arreglado en la base, misma causa | Nada |
| `ArreglosFinde23TextosUITests.test_panelSkeleton_…` | Rojo 3/3 | Verde a la primera (CI, tanda 4) | Ya arreglado en la base | Nada |

## Cuelgues rescatados al repetir

`NuevoRegistroExitoSiempreUITests` (tanda 1), `TransactionFormDecided02UITests` (tanda 2), `TransactionsCrudUITests`
(tanda 6) y `DividirBoletaPersonalizadoYVozUITests` (tanda 14), uno cada uno el 5-dic. En las tandas 1 a 5 de hoy no hubo
ningún cuelgue. No van a la cuarentena: un cuelgue suelto no se atribuye al caso, y `TransactionFormDecided02UITests` es
del lote de fallas visibles.

## Fallos sueltos que pasaron al repetir (el 5-dic, no cuelgues)

`AntExpensesAIProUITests`, `PanelHealthCompactUITests`, `StatisticsRecordsFilterObservationUITests`, `UXAudit22Lote08UITests`,
`PrimerosPasosPulidoCapturasUITests`, `RecordsLote8UITests`, `FlujoDetalleLineaUITests`, `ProjectedFlowUITests` y otro de
`AdaptiveNavigationUITests`. Anotados, sin tocar: el veredicto de la UI no los marca y ninguno repitió dos veces seguidas.

## Lo que queda

- Las tandas 6 a 14 de la corrida de hoy no habían terminado al cerrar. Si alguna saca un rojo que no está en esta
  tabla, va a la lista de rojos de PR.
- La cuarentena de las pruebas del 1-dic (tarjeta de crédito, cuenta archivada, Siri, textos grandes) pasó verde en las
  corridas del 5 y el 7-dic; su salida pide tres nocturnas seguidas y se deja como está.
