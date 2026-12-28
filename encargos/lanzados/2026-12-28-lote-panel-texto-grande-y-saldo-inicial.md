Yala
# Lote del Panel con texto grande, signo en cero y saldo inicial de Grupos
---
card: YAL-791
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/animaciones-resorte-c-guardar-presupuesto-mas
toca: Yala/App/Views/Panel/CashFlowWidget.swift, Yala/App/Views/Panel/NeedTrendWidget.swift, Yala/App/Views/Panel/TopCategoriesWidget.swift, Yala/App/Views/Panel/TopSubcategoriesWidget.swift, Yala/App/Views/Panel/CategoriesPieWidget.swift, Yala/App/Views/Panel/SubcategoriesPieWidget.swift, Yala/App/Views/Panel/TagsPieWidget.swift, Yala/App/Views/Panel/WeekdayBarPanelWidget.swift, Yala/App/Views/Panel/TrendsCarouselWidget.swift, Yala/App/Views/Panel/TrendChartView.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoChipView.swift, Yala/App/Views/Groups/GroupOpeningBalanceFormView.swift, YalaTests/LotePanelTextoGrande/, tickets/backlog/2026-12-22-widgets-pequenos-se-salen-de-192-pt.md, tickets/done/2026-12-22-widgets-pequenos-se-salen-de-192-pt.md, tickets/backlog/2026-12-04-cashflow-widget-signo-con-cero.md, tickets/done/2026-12-04-cashflow-widget-signo-con-cero.md, tickets/backlog/2026-12-04-saldo-inicial-grupos-reemplazo-al-guardar.md, tickets/done/2026-12-04-saldo-inicial-grupos-reemplazo-al-guardar.md, tickets/done/2026-12-27-lote-panel-texto-grande-y-saldo-inicial.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/animaciones-resorte-c-guardar-presupuesto-mas`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-animaciones-resorte-c-guardar-presupuesto-mas` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

Hallazgos pendientes de 2.4 sin decisión de producto abierta.
1. **YAL-686 · Widgets pequeños del Panel** se salen de sus 192 pt con texto grande o con cuatro necesidades (`tickets/backlog/2026-12-22-widgets-pequenos-se-salen-de-192-pt.md`). `BudgetsWidget` ya lo resuelve con `SmallCardMinHeightLayout`. También se corta el chip «Sigue el período elegido» de la ayuda.
2. **YAL-466 · Fechas de la gráfica del saldo** se montan con texto de accesibilidad.
3. **Entradas y salidas muestra «+0» o «-0»** porque el signo se decide antes de redondear (`tickets/backlog/2026-12-04-cashflow-widget-signo-con-cero.md`, `CashFlowWidget.swift`).
4. **Saldo inicial de Grupos:** el aviso de reemplazo se decide al abrir y no al guardar (`tickets/backlog/2026-12-04-saldo-inicial-grupos-reemplazo-al-guardar.md`, `GroupOpeningBalanceFormView`).

## Qué se pide

1. Mira primero el Panel con texto grande. Donde un widget pequeño se salga, usa el mismo molde de `BudgetsWidget`: mínimo 192 pt y crece con su contenido, a la par de su pareja. Con texto normal no cambia. Arregla también el chip de la ayuda.
2. Fechas del pie de la gráfica del saldo legibles con texto de accesibilidad, sin cambiar la gráfica a tamaño normal.
3. El signo de Entradas y salidas sale del valor que se pinta.
4. Al guardar el saldo inicial de Grupos se vuelve a consultar con el molde de `ChatGuidedReplaceGate`: si hay algo nuevo se enseña y se pide confirmar; si la consulta falla, error y no se guarda.
5. Pruebas en `YalaTests/LotePanelTextoGrande/`, capturas antes y después, tickets resueltos a `tickets/done/` y nota en `tickets/done/2026-12-27-lote-panel-texto-grande-y-saldo-inicial.md`.
6. Cierra YAL-686 y YAL-466 con `tablero cerrar`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies el Panel con texto normal.
- No cambies los cálculos de saldo.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Ningún widget pequeño se sale de su tarjeta con texto grande.
- Fechas legibles, sin «+0» ni «-0», y el reemplazo del saldo inicial se confirma al guardar.
- Pruebas en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (sesión lanzada, modo semi): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí, los cuatro puntos juntos.
Por qué: son arreglos acotados sobre moldes que ya existen. Alternativa descartada: partirlo, cuatro CI para cuatro cambios chicos.

**D2 · ¿Copio el molde de `BudgetsWidget` o lo comparto?** → Lo comparto: `SmallCardMinHeightLayout` deja de ser `private`.
Por qué: dos copias divergen. Sale una palabra del `toca:`; nadie más tiene ese archivo abierto. Descartada: duplicarlo.

**D3 · ¿Cómo quedan a la par las parejas de Tendencias y Distribución?** → `PanelWidgetsGrid` iguala el alto del par como ya lo hace Planificación.
Por qué: sin eso una tarjeta crece y su pareja no. También sale del `toca:`. Descartada: dejar la fila desigual.

**D4 · «Necesidades» con cuatro filas y texto normal** → crece también con texto normal.
Por qué: el ticket y la card lo piden («ni con cuatro necesidades») y hoy se sale. Todo lo que cabe en 192 pt sigue midiendo 192. Descartada: esconder la cuarta fila.

**D5 · ¿Qué fechas se quedan en la gráfica con letra enorme?** → La primera y la última siempre; las de en medio, solo si caben midiendo su ancho real. Si ni esas dos caben, bajan de letra lo justo.
Por qué: son las que dicen de cuándo a cuándo va la curva. Descartada: inclinarlas o ponerlas en dos líneas.

**D6 · Saldo inicial de Grupos** → la compuerta de Yala IA (`ChatGuidedReplaceGate`) se reutiliza tal cual en el formulario, al crear y al editar.
Por qué: misma regla, una sola lógica. Descartada: una segunda compuerta.

**D7 · ¿Crecen también los estados vacíos con texto normal?** → No: con texto normal todas miden 192 pt, salvo «Necesidades» con datos.
Por qué: el alto ideal de un vacío ya pasa de 192 y el Panel cambiaría para quien usa el texto de siempre. Descartada: dejar crecer todo.

**D8 · Importes cortados o diminutos dentro de las tarjetas pequeñas** → con texto de accesibilidad el importe baja a su línea o cede la barra.
Por qué: la tarjeta ya no se salía, pero decía «S/ 47…». Sale del `toca:` una pieza compartida, `PanelSmallBarRow`. Descartada: dejarlo como hallazgo.
