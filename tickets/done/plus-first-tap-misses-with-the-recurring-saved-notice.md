---
id: plus-first-tap-misses-with-the-recurring-saved-notice
status: done
priority: medium
area: "nuevo registro, panel, pruebas de interfaz"
created: 2026-12-02
updated: 2026-12-06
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

## Cierre (6-dic-2026, lote «fallas visibles de 2.3.1»)

**Ya no falla, y no hizo falta tocar nada.** Sobre `origin/2.3.1` de hoy (`c2f11d70c`) el caso pasa 4 de 4 en el
simulador iPhone 17 Pro, iOS 27.2 (una corrida suelta y otra con `-test-iterations 3`, 32-45 s cada una). Lo arregló el
lote del «+» único (`29d360777`, «un solo «+» en Panel, Registros y Estadísticas», 2-dic, posterior a la medición de
arriba): el «+» nuevo (`BotonMas`) retira el aviso de «Guardado» al abrirse (`alAbrir`) y el caso se adaptó a él. Era
la prueba contra el «+» viejo, no el producto de hoy. Captura del momento del toque (aviso debajo del «+»):
`capturas/plus-con-aviso-despues.png` del PR.
