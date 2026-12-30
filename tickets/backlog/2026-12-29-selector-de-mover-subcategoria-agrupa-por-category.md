---
id: 2026-12-29-selector-de-mover-subcategoria-agrupa-por-category
status: backlog
priority: low
area: "ci, categories"
created: 2026-12-29
updated: 2026-12-29
card: YAL-900
source: Encontrado en el destrabe diario del 29-dic-2026 (YAL-900)
---
# El selector para mover registros de una subcategoría puede tumbar el CI sin que nadie lo toque

`SubcategoryTransferViewModel.swift:83` agrupa con un diccionario cuya clave es `Category`. En builds incrementales el
compilador del CI pierde a veces la conformidad `Hashable` que da `@Model`, y el build cae. Ya pasó en el selector de
subcategorías (PR 1718, 25-dic) y en la plantilla de importación (PR 1782, 29-dic). Es la última copia de este patrón en
`Yala/` con esa forma (medido con `git grep` sobre `bbcc67f37`). Hoy compila.

**Arreglo:** agrupar por `persistentModelID`, en pasos con tipo, como `SubcategorySelectorViewModel.swift`.

**Cómo se sabe que está bien:** el selector enseña las mismas categorías y subcategorías en el mismo orden, con una prueba
que lo fije.
