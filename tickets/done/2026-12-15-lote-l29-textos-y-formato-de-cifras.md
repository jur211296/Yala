---
id: 2026-12-15-lote-l29-textos-y-formato-de-cifras
status: done
priority: medium
area: "formato, l10n, cash-flow-plan, chat-assistant"
created: 2026-12-15
updated: 2026-12-15
card: YAL-117
source: "encargo lanzado 2026-12-15 · lote L29 (YAL-104, YAL-68, YAL-106, YAL-105, YAL-93)"
---

# Lote L29 · Textos y formato de cifras

Miles desde 4 cifras en Perú, voseo parejo en Argentina, tres arreglos chicos y «Crear mi plan» estable.

## Qué se hizo

- **Cifras (YAL-104).** Todas las cifras de la app agrupan los miles desde 4 cifras, igual que los campos de monto
  (`CurrencyFormattingHelper.makeFormatter`, `minimumGroupingDigits = 1`). Lo que vio Jürgen sale con el idioma en
  español y la región Perú (`es_ES@rg=pezzzz`): CLDR no agrupaba hasta 5 cifras y la app escribía «S/ 1380.00 de
  S/ 1800.00» mientras el campo decía «1,380.00». Medido: es-PE, es-419, en-US, pt-BR y es-AR ya agrupaban y no
  cambian; cambian ese caso y es-ES.
- **Voseo (YAL-68).** Las tablas de `es-AR.lproj` van en voseo (21 con cambios): 230 formas de tú en `origin/2.4`, 0 ahora según el
  escáner (`LoteL29VoseoTests`). Se quedan en tú, a propósito, las frases de Siri (Siri entrena con el texto base y
  es-AR no tiene el suyo) y lo citado entre comillas.
- **Pulido (YAL-106).** (1) Yala IA reintenta dos veces (1,5 s y 3 s) las sugerencias del día antes de decir «no está
  disponible», solo con red: en el iPhone 14 un primer fallo suelto apagaba el chat. (2) El `/gate` documenta
  `--rojos-interfaz` al sellar, con su caso en el banco. (3) La fecha bajo la gráfica del Panel y el globo de la
  comparativa llevan el mes con mayúscula en inglés («Oct 20»), como el eje.
- **YAL-105** ya estaba arreglado en `origin/2.4` (PR #1482, `DevSeedDrafts.swift`): no se tocó.
- **Crear mi plan (YAL-93).** Dos causas. La semilla buscaba subcategorías por nombre y hay nombres repetidos
  («Otros» de Compras y de Hogar): ganaba la última que devolvía el almacén, sin orden fijo, y las compras «Otros»
  caían unas veces en Hogar y otras en Compras. Ahora gana siempre la de la categoría que va primero
  (`DevSeedService.subcategoryLookup`). Y la propuesta se ordenaba solo por monto: con montos iguales el orden salía
  de un diccionario que cambia en cada arranque. Ahora desempata por nombre y categoría
  (`FlujoCrearPlanLogica.ordenDeLaPropuesta`).

## Pruebas

`YalaTests/LoteL29Textos/` (4 suites, 18 casos): formato con 999, 1000 y 12480.5 en seis idiomas, escáner de tuteo,
la propuesta igual en 5 corridas barajadas, la semilla estable, la fecha corta en inglés y los reintentos. Cinco
mutantes (sin `minimumGroupingDigits`, sin desempate, sin ordenar la semilla, sin reintentos y la fecha vieja) ponen
rojas sus pruebas. Con las suites que leen es-AR, Siri, flujo de caja y chat: 280 casos en verde.

## Capturas

`~/Claude/entregas/2026-12-15-lote-l29-textos-y-formato-de-cifras/evidencia/`: Presupuestos con idioma español y
región Perú («S/ 1380.00» → «S/ 1,380.00»), Presupuestos vacío en es-AR («Presupuestos para ti · Crea…» →
«Presupuestos para vos · Creá…») y la Bandeja en es-AR («Apunta… Dile a Claude» → «Apuntá… Decile a Claude»).

## Decidido sin consultar

- Agrupar desde 4 cifras en todos los idiomas, no solo en Perú: es la regla de los campos, y es-ES escribía «1000,00».
- En la semilla, con nombres repetidos gana la subcategoría de la categoría con menor orden. Cambia lo que ve el QA:
  las compras «Otros» caen siempre en Compras › Otros (en la mayoría de corridas caían en Hogar › Otros).
- Siri sigue en tú en es-AR.
- El ticket nació aquí: el encargo lo daba en `tickets/backlog/`, pero no existía en `origin/2.4`.

## Encontrado, sin tocar

- Unos 40 `NumberFormatter()` sueltos fuera del helper no pasan por esta regla de miles.
- Las etiquetas compactas del periodo anterior («vs 29dic-4ene», `PreviousPeriodHelper`) tienen su propio estilo.
- Futuros como «verás aquí» en es-AR: son léxico, no tuteo.
