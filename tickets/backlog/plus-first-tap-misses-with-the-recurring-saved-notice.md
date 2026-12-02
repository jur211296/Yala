---
id: plus-first-tap-misses-with-the-recurring-saved-notice
status: backlog
priority: medium
area: "nuevo registro, panel, pruebas de interfaz"
created: 2026-12-02
updated: 2026-12-02
owner: frank
source: "gate del lote L07 (primer uso sin tropiezos), 2-dic-2026"
---

# El primer toque al «+» no abre su menú con el aviso «Guardado · se repetirá cada mes» visible

## Lo medido (2-dic-2026, simulador iPhone 17 Pro, iOS 27.2)

`TransactionFormDecided02UITests/test_afterThreeRecords_thePlusTakesTheFirstTapWithTheNoticeVisible` cae en la línea 236
(«El primer toque al «+» no abrió su menú con el aviso visible»), tres veces seguidas: en el gate del lote L07, aislado
sobre ese árbol y **aislado sobre `origin/2.3.1` sin ningún cambio** (`98bc042e1`). No lo causa el lote L07. El centinela
del simulador dio «estuviste solo» en las corridas.

En la captura del fallo el aviso que queda es «Guardado · se repetirá cada mes» (el de «Hacer recurrente»), y queda
DEBAJO del «+», no encima de su mitad baja como suponía la prueba al tocarlo en `dy: 0.1`. Inferido, sin medir: el aviso
de recurrente cambió de alto o de sitio desde que se escribió el caso (`8fbad02fd`, «Hacer recurrente enseña la pantalla
de éxito al guardar»), o el toque cae en la franja del aviso.

## Qué falta

1. Ver el vídeo del `.xcresult` del gate (el fallo lo deja) y decidir si es la prueba (punto de toque) o el producto (el
   «+» no recibe el primer toque con el aviso puesto, que es lo que la decisión L2-5 quería evitar).
2. Arreglar lo que sea y dejar el caso verde, o pasarlo a la cuarentena con PR propio.
