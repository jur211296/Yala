---
id: receipt-line-portions-row-crushes-names-at-large-text
status: done
priority: low
area: dividir-boleta
created: 2026-12-21
updated: 2026-12-22
source: "Encargo 2026-12-21-tanda-ios-pulido-boleta-conciliador-y-aviso-prestamo (YAL-667), hallado en las capturas"
---

# Con texto muy grande, «Porciones» y «%» aplastan el nombre de cada persona

En la hoja de la línea de «Dividir una boleta», modo Porciones, con el tamaño de texto de accesibilidad AX3 y el iPhone
17 Pro (iOS 27.3): los botones − ×N + se quedan con el ancho de la fila y el nombre y el importe salen en una columna de
una letra («C / a / r / l / a»), cortada por la derecha. Ya pasaba antes de esa tanda, que no tocó la fila.

Falta: que a tamaños de accesibilidad el selector baje a su propia línea, como pide `swiftui-ds.md` («Una fila
concepto-importe a tamaños de accesibilidad baja el importe a su propia línea», `AdaptiveRowStack`). En «%» pasa igual (visto en las capturas del 22-dic). Mirar también los
campos de % y de Monto de la misma fila. Se ve con
`YalaUITests/PulidoBoletaConciliadorAviso20261221#test_capturas_boletaTextoGrande` (`TEST_RUNNER_CAPTURA_DIR`).

## Resolución (2026-12-22, YAL-698)

A tamaños de accesibilidad, el − ×N + y los campos de % y Monto bajan a su propia línea; a tamaño normal la fila no cambia.
Prueba: `ArreglosChicosAppUITests#test_boleta_conTextoMuyGrande_elNombreSeLee`.
