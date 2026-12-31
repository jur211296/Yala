---
id: 2026-12-29-paridad-panel-filtros-y-distribucion
status: done
priority: medium
area: "web, app, panel"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Settings/ExchangeRatesSheet.swift
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/panel/Tarjetas.tsx
---
# Paridad app y web: Panel: filtrar y tocar

**Qué gana la persona.** Más filtros, tocar una categoría y ver la torta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-panel-filtros-y-distribucion`: ahí está cada diferencia con su captura.

## Arreglos

### El Panel de la web tiene menos filtros (PANEL-21, media)

- **En el iPhone:** También filtras por categoría, subcategoría, tipo, monto, nota y una fecha tocada en la gráfica, y el filtro te acompaña a otras pantallas.
- **En la web:** Solo cuenta, necesidad, etiqueta y moneda, y únicamente en el Panel.
- **Ejemplo, y prueba de cierre:** Ver el Panel solo con «Comida» se puede en el iPhone; en la web hay que ir a Estadísticas.
- **Arreglo:** Web: usar en el Panel la hoja de filtros de Registros y llevar los filtros al abrir otra pantalla.
- **Código iPhone:** `Yala/App/Views/Panel/Components/PanelFilterControlBar.swift:50`, `Yala/App/Views/Panel/Components/PanelFilterControlBar.swift:41`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:54`

### Tocar una categoría no la filtra (PANEL-22, media)

- **En el iPhone:** Tocas un trozo de la torta o una fila y eliges «Ver solo» u «Ocultar».
- **En la web:** Las filas no se tocan; solo el título lleva a Estadísticas.
- **Ejemplo, y prueba de cierre:** Quieres ver el Panel sin «Vivienda»: en el iPhone son dos toques.
- **Arreglo:** Web: el menú «Ver solo / Ocultar» que ya existe en Estadísticas, también aquí.
- **Código iPhone:** `Yala/App/Views/Panel/PanelWidgetSection.swift:15`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:456`

### La Distribución de la web no tiene torta ni comparación (PANEL-23, media)

- **En el iPhone:** Tortas de categorías, subcategorías, necesidades y etiquetas, con el total y la variación contra el período anterior.
- **En la web:** Una lista de los cinco primeros con su barra, sin total ni variación.
- **Ejemplo, y prueba de cierre:** El iPhone enseña «2,400, 12 % menos que el período anterior» sobre la torta; la web no.
- **Arreglo:** Web: añadir total y variación en la cabecera; la torta ya existe en Estadísticas.
- **Código iPhone:** `Yala/App/Views/Panel/PieChartVariationHeader.swift:33`, `Yala/App/Views/Panel/CategoriesPieWidget.swift:12`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:431`

### Las tarjetas de cuentas no tienen menú (PANEL-26, media)

- **En el iPhone:** Mantener presionada una cuenta ofrece «Filtrar por esta cuenta» y «Editar»; también puedes cambiar el diseño de la tarjeta.
- **En la web:** Tocar una cuenta solo abre su detalle; el diseño no se cambia ni se ve.
- **Ejemplo, y prueba de cierre:** Pones una foto en tu tarjeta BCP en el iPhone: en la web sigue lisa.
- **Arreglo:** Web: menú con filtrar y editar. El diseño, leerlo de la preferencia ya sincronizada.
- **Nota:** El diseño de tarjeta es también del área de Cuentas.
- **Código iPhone:** `Yala/App/Views/Panel/PanelAccountChipsRow.swift:121`, `Yala/App/Views/Panel/PanelAccountChipsRow.swift:124`, `Yala/App/Views/Panel/DisenoTarjeta/CardDesignEditorView.swift:82`
- **Código Web:** `webapp/src/client/app/Panel.tsx:119`

### La tabla de tasas se agrupa distinto (PANEL-51, baja)

- **En el iPhone:** Por continente y con banderas.
- **En la web:** «Tus monedas» y «Todas las monedas», y explica por qué una tasa lleva «≈».
- **Arreglo:** Nada urgente. «Tus monedas» arriba sería buena idea en la app.
- **Código iPhone:** `Yala/App/Views/Settings/ExchangeRatesSheet.swift:11`
- **Código Web:** `webapp/src/client/app/Divisas.tsx:213`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (30-dic-2026, YAL-881)

- **PANEL-21.** El Panel de la web filtra con la misma hoja que Registros y Estadísticas: categoría, subcategoría, tipo, monto y nota, además de
  lo que ya tenía. El filtro acompaña a las otras pantallas. **Aplazado:** filtrar al tocar una fecha de la gráfica.
- **PANEL-22. Aplazado entero:** el menú «Ver solo / Ocultar» al tocar una categoría.
- **PANEL-23.** Categorías, subcategorías, necesidades y etiquetas llevan su torta, su total y la variación contra el período anterior. La torta
  solo se mira.
- **PANEL-26.** Cada cuenta de la barra lateral y del Panel tiene un menú con «Filtrar por esta cuenta» y «Editar». El diseño de la tarjeta ya
  se leía desde YAL-869.
- **PANEL-51.** En la app, la tabla de tasas empieza por «Tus monedas»: las secundarias y las de tus cuentas.

**Aplazado por Jürgen (29-dic, 19:50):** tocar una gráfica o sus filas, hasta que elija entre las propuestas A, B y D. Lo aplazado va con la
implementación de la que elija.
