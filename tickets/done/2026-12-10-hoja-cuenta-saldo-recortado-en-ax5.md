---
id: 2026-12-10-hoja-cuenta-saldo-recortado-en-ax5
status: done
priority: low
area: accounts
created: 2026-12-10
updated: 2026-12-17
source: Visto en las capturas AX5 del conciliador (encargo 2026-12-09-conciliador-2-4-construir). Ya pasaba antes de ese cambio.
---
# Hoja de la cuenta: «Así se forma tu saldo» recorta fechas e importes con el texto más grande

## Qué ve la persona

Con el texto de accesibilidad al máximo (AX5), en la hoja de una cuenta, el bloque «Así se forma tu saldo» corta:

- la etiqueta de la primera fila: «Saldo al 27…» en vez de «Saldo al 27 oct»;
- los importes: «S/5,5….00» en vez de «S/ 5,500.00» y «S/5,….70» en vez de «S/ 5,159.70».

No se puede leer cuánto entró ni el saldo. Captura: `capturas/2026-12-09-conciliador-2-4/ax5-01-entrada.png`.

## Dónde

`Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift`, `balanceEquation` (línea 400 el 10-dic-2026). Las filas ponen
etiqueta e importe lado a lado; con texto de accesibilidad el importe debería bajar bajo la etiqueta
(`AdaptiveRowStack`), como en el resto de filas de concepto + importe.

## Hecho cuando

En AX5 se leen enteras las cuatro filas (saldo inicial, entró, salió, saldo hoy) y, a tamaño normal, la hoja queda
igual píxel a píxel.

## Cierre (2026-12-17)

Las etiquetas y los importes ya se leían enteros desde el 15-dic (lote de texto grande, commit `b148d567d4`, que apiló las
filas con `AdaptiveRowStack`). Quedaba un resto: la columna del signo medía siempre 12 pt y a AX5 el «+» de «Entró» se
recortaba y se leía «−». Ahora crece con el texto, solo en los tamaños de accesibilidad. El mismo ancho fijo estaba en la
hoja «Tu saldo hoy» (`BalanceLiveAnchorEducationSheet`) y se arregló igual. Lo cubre `PulidoChico24UITests`.
