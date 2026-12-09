---
id: pdf-statement-pages-without-currency-pick-no-account
status: backlog
priority: low
area: image, ai
created: 2026-10-08
updated: 2026-12-08
source: banco multipágina del ticket pdf-statement-reads-only-the-first-page (2026-10-08)
---

# Las páginas de un extracto que no escriben la divisa salen sin cuenta

## Qué le pasa al usuario

Lee un estado de cuenta en PDF de varias páginas. Muchos bancos escriben «$» o «S/» solo en el resumen de la primera
página; en las de detalle, la columna de importes va sin símbolo. Desde el 2026-10-08 cada página se lee sola, así que
los movimientos de esas páginas llegan **sin divisa** y su borrador no casa con ninguna cuenta: la persona tiene que
elegir la cuenta en cada fila.

## Lo medido (2026-10-08)

- Banco `gateway/bench/results/2026-10-08-multipagina/`, extracto `stmt-us`: las páginas de detalle vuelven con
  `currency: null`, que es lo que el prompt pide cuando no hay ningún indicador (4 de 4 en la primera corrida).
- En la app, `VisionDraftFactory` → `DraftBuilder.findAccount(byCurrency:)` no encuentra cuenta sin divisa.

## Qué se podría hacer

Si otra página del MISMO PDF trajo divisa (una sola), heredarla en las que volvieron con `null`, antes de crear los
borradores. Medirlo con `stmt-us` y comprobar que no pisa una divisa que la página sí escribió.

## Avance (2026-12-08, Tutoriales y guías 2.4, parte 2)

- Hecho: `PDFPageImport.documentCurrency` y `PDFPageImport.inheritingDocumentCurrency` heredan la moneda que escribe UNA
  sola página en las que volvieron sin ella, sin pisar la que la página sí escribió y sin tocar nada con dos monedas
  (`PDFDocumentCurrencyTests`). Lo usa la lectura nueva del estado de cuenta (`EstadoDeCuentaLector`, «Empieza con tu
  último mes» en la bienvenida), que lee el PDF entero antes de crear los borradores.
- Falta: la hoja de la foto de siempre (`ImageSelectionView.read`) crea los borradores página a página y no sabe qué
  páginas son del mismo PDF; cablearla pide juntar las respuestas por documento antes de `VisionDraftFactory`. Quedó fuera
  del encargo (fichero fuera de su `toca:`). Con eso este ticket se cierra.
