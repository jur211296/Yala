Yala
# Maquetas: explorar tus datos tocando la Distribución, igual que en el Panel
---
card: YAL-842
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: docs/propuestas/2026-12-29-drill-through-distribucion/, tickets/done/maquetas-drill-through-distribucion.md, tickets/backlog/implementar-drill-through-distribucion.md
---

## Contexto

Escrito el 2026-12-29 a las 14:38 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4. Card YAL-842.

Jürgen dijo el 29-dic-2026 a las 14:34 (hora de Lima): «Tengo un problema en la app de sinergia entre vistas. En el panel, los widgets de distribución al hacerles clic filtran según la categoría, subcategoria, etc. pero en la vista de distribución no, llevan a otra página que no se cuando se creó y no sirve de mucho realmente porque es cero interactiva. Se me hace difícil hacer dril throug mis datos».

Lo que se leyó en `origin/2.4` (6dbedc93a) antes de escribir esto; vuelve a comprobarlo en la versión desde la que arranques:

- **La vista de Distribución** es la pestaña Distribución de Estadísticas: `Yala/App/Views/Statistics/CategoriesTabView.swift`, dentro de `DetailContainerView.swift`. Muestra tortas, el flujo de dinero (Sankey), necesidades y listas.
- **La página de destino** es el detalle de una categoría, `Yala/App/Views/Statistics/StatisticsCategoryDetailView.swift`. En Distribución, tocar una categoría en la torta, en el Sankey o en la lista llama a `openCategory`, que abre esa página sin poner ningún filtro. Muestra lo gastado, la comparación con el período anterior y su porcentaje, las subcategorías (no se pueden tocar para bajar) y los últimos 5 registros. Solo se puede tocar un registro para abrirlo o usar «Ver en Registros», que filtra por esa categoría y pasa a Registros. «Atrás» vuelve a Distribución como estaba.
- **Origen de esa página:** PR #915, «Estadísticas: tocar una categoría abre su detalle (decisión 25 de 2.3)», https://github.com/jur211296/Yala/pull/915, creado el 11-nov-2026 a las 20:17 e integrado en 2.3 ese mismo día a las 21:06 (hora de Lima). Venía de la decisión 25 de la revisión 2.3 (opción B1, 9-nov) y reemplazó el filtro directo por categoría. Se cambió una vez más el 23-dic-2026 por el signo de las devoluciones.
- **Otros toques en Distribución:** subcategorías, etiquetas y necesidades no abren esa página; filtran u ocultan con la misma lógica del Panel.
- **Panel:** `Yala/App/Views/Panel/CategoriesPieWidget.swift`, `SubcategoriesPieWidget.swift`, `TagsPieWidget.swift`, `TopCategoriesWidget.swift` y `TopSubcategoriesWidget.swift`, conectados en `PanelWidgetSection.swift` mediante `askPanelSegment` y `PanelViewModel.segmentChoice`. Al tocar una porción, burbuja o fila, sin salir del Panel, se filtra por ese elemento; tocar otra vez el mismo quita el filtro. Si ya hay algo oculto, `Yala/App/Views/Filters/SegmentFilterChoiceSheet.swift` pregunta si ver solo ese elemento, ocultarlo o quitar el filtro. Los filtros viven en `SessionState` y acompañan a la persona a otras pantallas. La flecha del encabezado de la tarjeta lleva a Estadísticas › Distribución.
- Si hoy se filtra por una categoría en Distribución, el reparto del iPhone sigue mostrando todas y atenúa las demás, con porcentajes sobre el total.

### Trabajos de paridad que hay que tener en cuenta

Hoy corren o están en cola lotes de la auditoría de paridad entre la app y la web. No chocan con esta sesión porque aquí no se cambia código de la app. Revisa solo para leer:

- `paridad-panel`: iguala las cifras del Panel y aplica «Solo gastos».
- `paridad-panel-ocultar`: respeta en la web lo que se oculta y ordena en el Panel.
- `paridad-estadisticas`: iguala cifras de Estadísticas, sobre todo en la web.
- `paridad-iphone`: corrige cálculos en el iPhone y toca `CategoriesTabView.swift`, el flujo de dinero y `FilterService.swift`; entre otras cosas, las devoluciones deben restar.
- `paridad-solo-gastos` y `paridad-compartido`: «Solo gastos» y los interruptores de gastos compartidos.

Para olas posteriores quedan, en `tickets/backlog/`, `2026-12-29-paridad-estadisticas-filtros-y-toques-1.md`, `2026-12-29-paridad-estadisticas-filtros-y-toques-2.md`, `2026-12-29-paridad-panel-filtros-y-distribucion.md` y `2026-12-29-paridad-registros-filtros.md` (si ya terminaron, búscalos en `tickets/done/`). Anota en el ticket de implementación qué cambia para la web y en qué orden conviene hacerla, para que la web no quede distinta. Respeta las decisiones ya aprobadas: una devolución resta en los gráficos por categoría; la Comparativa corta en hoy; el ojo tapa todos los montos; con «Solo gastos» se muestra solo lo gastado; los interruptores de Compartido cuentan igual.

## Qué se pide

1. **Diagnóstico del recorrido actual**, con capturas reales nuevas tomadas en el simulador con datos de muestra: Panel (antes y después de tocar para filtrar), vista Distribución y página de detalle de la categoría. Usa la misma categoría y el mismo período para que se puedan comparar. Explica en pocas líneas qué hace hoy cada toque en cada vista y dónde se corta la exploración.
2. **Mobbin es obligatorio.** Usa el conector Mobbin para buscar patrones de drill-through en apps de finanzas: tocar una porción y filtrar, migas de pan, bajar de categoría a subcategoría, comercio y registros, y volver. Incluye en el artifact las referencias encontradas, con su enlace, la app de origen y qué patrón tomas de cada una. Puedes mirar también `~/Claude/referencias-ui/README.md`. No copies marcas. Si no puedes usar Mobbin, pregunta en vez de reemplazarlo por otra cosa.
3. **2 o 3 propuestas claramente distintas**, con una marcada como **recomendada** y el motivo. En todas, tocar un elemento debe permitir bajar de categoría a subcategoría, comercio y registros, y volver un nivel o quitar el filtro. Comprueba qué datos de comercio existen hoy en la app y qué hacer con registros sin comercio. Prevé también etiquetas, necesidades, «Sin categoría», «Otros», estados vacíos y cómo se conserva la acción de ocultar.
4. **Una sola interacción** para Panel, Distribución y las demás vistas de Estadísticas (Resumen, Tendencias, Registros y el flujo de dinero). Muestra cómo se conservan los filtros y el período al pasar de una vista a otra. En cada propuesta explica qué pasa con la página actual de detalle de categoría: quitarla, convertirla o integrarla, y dónde queda lo que hoy muestra.
5. **Entregable:** un único artifact visual interactivo de Claude, fiel a los componentes reales de la app 2.4 (toma colores, tipografía, íconos y tarjetas del sistema de diseño, `Yala/App/DesignSystem/`), en modo claro y, si puedes, también oscuro. Jürgen debe poder tocar las porciones y filas, bajar hasta un registro, volver y votar la propuesta que prefiere. Nada de Markdown ni PDF como entregable para Jürgen. Todo en español neutro latinoamericano. Guarda una copia del artifact y las capturas en `docs/propuestas/2026-12-29-drill-through-distribucion/`.
6. **Revisa cada imagen y cada estado importante del artifact**, uno por uno, en tamaño de iPhone pequeño y en escritorio: sin textos encimados o cortados, sin elementos rotos, fiel a la app y sin capturas viejas. Corrige lo que encuentres antes de entregar.
7. **No implementes código de la app.** Son solo propuestas que Jürgen vota. Deja listo el ticket `tickets/backlog/implementar-drill-through-distribucion.md`, con `status: backlog`, para encolarlo cuando él elija: enlace al artifact, archivos que tocaría cada propuesta (partiendo por la recomendada, en piezas de unos 15 archivos), criterios de aceptación, pruebas que cambiarían porque hoy fijan el comportamiento del detalle (la decisión 25 de 2.3) y coordinación con los lotes de paridad. No lo encoles.
8. **Simuladores.** Tienes permiso para usar un segundo simulador, con tope de 2 en la Max y 1 en la Mini. Usa solo datos de muestra. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; después enciende el simulador y captura. Compila una vez. No solapes compilación, simulador y pruebas de interfaz.
9. **Entrega.** Actualiza tu rama sobre la base una sola vez antes de abrirlo, y abre un solo PR hacia `2.4` con `Part of YAL-842` en el cuerpo; déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). No frenes la entrega ni la sesión por el resultado de revisiones automáticas ni por otros trabajos.
10. **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto fuera de las propuestas, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- El código de la app iOS, la web, `gateway/`, `mcp/` y las pruebas existentes.
- Los tickets de paridad y cualquier otro ticket que no esté en el `toca`.
- No despliegues nada ni uses datos reales de usuarios en las capturas.

## Cómo se sabe que está bien

- El artifact muestra con capturas reales el Panel, Distribución y la página de detalle actual, cita las referencias de Mobbin y permite recorrer y votar 2 o 3 propuestas, una recomendada.
- En cada propuesta se puede bajar de categoría a subcategoría, comercio y registros, y volver; funciona igual en Panel, Distribución y Estadísticas, y dice qué pasa con la página actual.
- Todas las imágenes fueron revisadas y no tienen textos encimados ni capturas viejas.
- El PR hacia `2.4` solo cambia las rutas del `toca`, y el ticket de implementación queda en `tickets/backlog/` sin encolar.

## Cierre

Escribe la nota de cierre en `tickets/done/maquetas-drill-through-distribucion.md` con el enlace al artifact, la propuesta recomendada y la ruta del ticket de implementación. Cierra la card YAL-842 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact. No esperes el voto de Jürgen con la sesión abierta.

El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, apaga y limpia los simuladores que usaste y borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en semi: lo menor y reversible se asume con la recomendación. Se discuten en el PR.

**D1 · ¿Tamaño?** → Una pieza: artifact + capturas + ticket. La implementación va partida en el ticket.
Por qué: aquí no se toca código de la app.

**D2 · ¿Qué es «comercio» en Yala?** → La descripción del registro, normalizada (`MerchantCanonicalizer`), como ya hacen
«Dónde gastas» del Panel y los gastos hormiga. Sin descripción: fila «Sin descripción», que también se abre.
Por qué: no hay campo de comercio en el registro, y otra regla daría totales distintos a los del Panel.

**D3 · ¿Qué tres propuestas?** → A «Baja en el sitio» (recomendada), B «Filtro cruzado», C «Hoja para explorar».
Por qué: son tres sitios distintos donde puede ocurrir la bajada: dentro de la tarjeta, repartida en la página o encima.

**D4 · ¿Datos de la maqueta?** → Los de la siembra `realista` con la que se sacan las capturas, leídos del simulador.
Por qué: así las cifras de la maqueta y las de las capturas coinciden. Alternativa descartada: datos inventados.

**D5 · ¿Dónde se guarda el voto?** → En el propio artifact, con botón para copiarlo como respaldo.

**D6 · ¿Capturas a mano o con conductor?** → Conductor XCUITest temporal que no entra en el PR.
