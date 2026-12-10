---
id: 2026-12-10-hoja-cuenta-saldo-recortado-en-ax5
status: backlog
priority: low
area: accounts
created: 2026-12-10
updated: 2026-12-10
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
