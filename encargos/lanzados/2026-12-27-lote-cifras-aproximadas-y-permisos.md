Yala
# Lote de cifras aproximadas y permisos: «≈» que faltan y avisos en silencio
---
card: YAL-787
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Views/Planning/ScheduledPaymentsListView.swift, Yala/App/Views/Planning/Components/ScheduledPaymentStatusViews.swift, Yala/App/ViewModels/ScheduledPaymentsViewModel.swift, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/Views/Panel/TrendsCarouselWidget.swift, Yala/App/Views/Panel/TrendChartView.swift, Yala/App/Views/Settings/PermissionsSettingsView.swift, YalaTests/LoteAproximadosYPermisos/, tickets/done/2026-12-27-lote-cifras-aproximadas-y-permisos.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Lote «Cifras aproximadas y permisos», aprobado por Jürgen con t2582u.
1. **«Te falta pagar»** de Pagos planificados lleva «≈» por montos estimados, pero no cuando la duda viene de una tasa de cambio aproximada (PR #1714). Ver `ScheduledPaymentsListView.swift` y `ScheduledPaymentCalendarLogic.monthEstimates` en `ScheduledPaymentStatusViews.swift`. La tarjeta pequeña del Panel (`pendingIsEstimate` en `PanelViewModel`) enseña la misma cifra.
2. **Gráfica de saldo del Panel** no llevaba el «≈» de la cifra grande (hallazgo del 25-dic). El PR #1729 ya lo puso en la cifra de la tarjeta «Saldo» de `TrendsCarouselWidget`. Comprueba qué queda sin marca: el lado de inicio, el globo o la cifra al recorrer la gráfica.
3. **Totales de Ingresos y Gastos de Tendencias del Panel** siguen sin «≈»: el Panel no calcula esa marca (PR #1729, `trendTotalIsApproximate`). En Estadísticas › Tendencias ya existe (`StatisticsViewModel.totalIncomeIsApproximate` y `totalExpenseIsApproximate`): usa ese mismo criterio.
4. **«Permisos de Yala»** dice «Permitido» aunque iOS entregue los avisos en silencio, solo en el Centro de notificaciones (visto en `tickets/done/qa-liveactivity-canales-iphone-14.md`). Ver `PermissionsSettingsView.swift`.

## Qué se pide

1. «Te falta pagar» y los demás totales de Pagos planificados, incluida la tarjeta pequeña del Panel, llevan «≈» también cuando alguno de sus importes usa una tasa de cambio aproximada, con el mismo umbral que el resto de la app.
2. Gráfica de saldo del Panel: revisa lo que queda sin «≈» y ponlo donde la cifra mostrada sea aproximada. Si ya estaba todo resuelto, dilo con evidencia.
3. Totales de Ingresos y Gastos de Tendencias del Panel con «≈» cuando corresponda, igual que en Estadísticas.
4. «Permisos de Yala»: si las notificaciones están permitidas pero iOS no las muestra en la pantalla bloqueada ni como tiras, la fila lo dice con un texto claro en español neutro y lleva a los ajustes de notificaciones de iOS.
5. Una prueba por punto en `YalaTests/LoteAproximadosYPermisos/`. Capturas antes y después. Nota en `tickets/done/2026-12-27-lote-cifras-aproximadas-y-permisos.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies los importes calculados: solo la marca «≈».
- No rediseñes Pagos, el Panel ni Ajustes.
- No cambies cómo se pide el permiso de notificaciones.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Cada uno de los tres sitios muestra «≈» con datos aproximados y no lo muestra con datos exactos.
- «Permisos de Yala» distingue «Permitido» de la entrega en silencio.
- Pruebas de `YalaTests/LoteAproximadosYPermisos/` en verde.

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

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Tamaño** → cabe en un PR.
Por qué: cuatro marcas sobre cálculos que ya existen. Alternativa descartada: partirlo por pantallas (comparten `PanelViewModel`).

**D2 · ¿El «≈» de Pagos por tasa usa el umbral del 5 %?** → sí, y se suma al «≈» de monto variable, que sigue saliendo con cualquier importe estimado.
Por qué: el encargo pide el umbral de la app para la tasa y no reabre la regla de YAL-773. Alternativa descartada: pasar también los variables por el umbral.

**D3 · Gráfica de saldo, ¿qué queda sin marca?** → el lado de inicio, el globo, la cifra al recorrerla, el promedio y las cifras de la vista de semana. Se marcan con la duda de cada punto.
Por qué: `TrendDataProcessor` ya valora cada día con su tasa y solo guardaba la duda del último. Alternativa descartada: marcar todos los puntos con la señal del final, que mentiría en los días exactos.

**D4 · Archivos fuera del `toca:`** → `TrendDataProcessor`, `PanelTrendSummaryLogic` y `FlujoMotorMesEntrada` guardan la duda que ya calculaban y tiraban.
Por qué: recalcularla en el Panel duplicaría una pasada por el historial. Ninguna sesión viva ni PR abierto los toca. Los importes no cambian.

**D5 · Ingresos y Gastos al recorrer la gráfica** → sin marca, como en Estadísticas.
Por qué: el encargo pide el mismo criterio que Estadísticas.

**D6 · ¿Cuándo es «en silencio»?** → notificaciones permitidas, sin pantalla bloqueada y sin tiras. Con una de las dos encendida sigue «Permitido».
Por qué: es lo que pide el encargo. El texto no nombra el Centro de notificaciones, porque también puede estar apagado.
