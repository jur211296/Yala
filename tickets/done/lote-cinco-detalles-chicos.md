---
id: lote-cinco-detalles-chicos
status: done
priority: low
area: "scheduled-payments, conciliador, importar24, qa"
created: 2026-12-25
updated: 2026-12-25
card: YAL-773
source: "encargo 2026-12-25-lote-cinco-detalles-chicos; hallazgos del 24-dic (YAL-770, YAL-768)"
---

# Lote de cinco detalles chicos

## Qué cambia para quien usa la app

- **Pagos de monto variable.** La fila dice «≈ -S/ 90.00» (decía «-≈ S/ 90.00»). «Te falta pagar», «Pagaste X de Y», las cápsulas
  del calendario, el total del día y la tarjeta pequeña del Panel llevan «≈» cuando suman alguno. Uno ya pagado va sin marca.
- **Conciliación con letra grande.** El mes sale entero en la cabecera y la barra dice «Mes», como ya hacía el ciclo de una tarjeta.
- **«Seguir con los 6».** El texto tiene aire a los lados: el botón que necesita más ancho lo toma del otro. Vale también para los dos
  botones de la conciliación.
- **PDF con texto.** Un comercio que el banco parte en dos líneas se lee en su orden: «Corp Peruana de Restaurantes SAC», no «Corp
  Restaurantes Peruana de SAC».

## Lo que cambia para quien trabaja en el repo

- `ConciliadorUITests#test_regalo_pdf_resultado_registrar` pasa en iPhone SE: sube la fila por encima del panel antes de tocarla.
- `bash-variable-pegada.sh` mira también los scripts sin `git add` que Git no ignora.
- `.claude/rules/ci-qa.md`: el registro de un job se lee con `curl` y el token de `gh`; sirve en la Mini y en la Max.

## Lo que hay que saber

- El PDF: PDFKit da a las dos líneas de una celda cajas que se pisan, y `columnText` las juntaba en una fila ordenada por posición.
  Ahora ordena por celda. Si el nombre entero no cabe antes de la columna siguiente, lo que sobra va en la línea de debajo: correr un
  importe de columna cambiaría un cargo por un abono.
- «≈» en un total de pagos marca montos estimados. Una conversión con tasa aproximada en ese total sigue sin marcarse, como antes.
