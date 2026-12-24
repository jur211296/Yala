Yala
# Build 7 · Lote 1: ayuda de widgets internos sin desborde, quitar «Ir a» de Estadísticas, × en «Presupuestos para ti» y logos reales de IA en Integraciones
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-677
pruebas-pesadas: si
toca: Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoContent.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoPreviewFactory.swift, Yala/App/Views/Statistics/InsightsTabView.swift, Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift, Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift, Yala/App/Logic/PresupuestosIA/SugerenciasPresupuestoEstado.swift, Yala/App/Views/Settings/Integraciones/IntegracionComponentes.swift, Yala/App/Logic/Integraciones/IntegracionKind.swift, Yala/Resources/Assets.xcassets/IntegracionLogoClaude.imageset, Yala/Resources/Assets.xcassets/IntegracionLogoChatGPT.imageset, Yala/Resources/Assets.xcassets/IntegracionLogoGrok.imageset, YalaTests/Build7Lote1AyudaWidgetsYAjustes, capturas/2026-12-21-build7-lote1
release: no

## Contexto
Comentarios de Jürgen del 21-dic-2026 sobre la build 7 de 2.4 (t2513u, t2514u y t2515u), con su luz verde para encolar todo (t2517u: «Encola todo lo que te he ido pasando»). Card YAL-677 (paraguas YAL-676).
Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

Hechos verificados en origin/2.4:
1. **Hojas de ayuda de widgets internos.** «Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift» arma la hoja: con la mascota encendida empieza con la Gota que habla («Te explico qué te muestra <widget>…»), luego «previewBox» (solo «isInPanel»), luego el bloque «Con tus datos». «previewBox» mete la vista previa en un ZStack con «.frame(height: kind.previewBoxHeight)», un alto fijo por tipo (280 para tendencia, flujo de caja, presupuestos, registros recientes y barras por día; 320 y 380 para otros; «WidgetInfoContent.swift»), sin recorte. Un ZStack con alto fijo no recorta: si el widget es más alto que la caja, se dibuja centrado y se sale por arriba y por abajo, encima de sus vecinos. En «Tendencia de saldo» mediano/grande, «TrendsCarouselWidget» suma cabecera, la píldora «Ver proyectado», la gráfica («AdaptiveChartHeight(base: 170)», que crece con el ancho en iPhone grandes), la fila de inicio/fin, la leyenda de proyección si está activa y el padding de tarjeta: puede pasar de 280. Jürgen vio la vista previa pisando la burbuja de arriba y «Con tus datos» abajo.
2. **«Ir a» en Estadísticas.** Al final de Estadísticas › Resumen, «InsightsTabView.swift» (línea ~146) monta «ResumenIrA» («ResumenOpcionB/ResumenOpcionBViews.swift»), accesos fijos a Distribución, Tendencias, Registros y Presupuestos, con el título «resumenB.goTo.title» = «Ir a».
3. **«Presupuestos para ti».** La tarjeta de entrada «PresupuestosParaTiEntrada» («Planning/PresupuestosIA/PresupuestosParaTiView.swift», montada en «BudgetsListView») muestra «Te propongo S/ …» y «Ver propuesta ›», sin forma de descartarla. Ya existe la persistencia de descarte: «SugerenciasPospuestas» («Logic/PresupuestosIA/SugerenciasPresupuestoEstado.swift», clave «presupuestosIA.pospuestas», en el teléfono), que usa «Ahora no» del detalle de presupuesto y que «PresupuestosIADatos» ya respeta al armar las candidatas. La entrada y la hoja de «Presupuestos para ti» no la llaman.
4. **Integraciones › Asistentes.** «IntegracionIcono» («Settings/Integraciones/IntegracionComponentes.swift») dibuja «Image(systemName: kind.icono)»; «IntegracionKind.icono» da a Claude «sparkle», a ChatGPT «bubble.left.and.text.bubble.right.fill» y a Grok «xmark». Se usa en la lista, el detalle y la hoja de ayuda. Ya existen los logos reales a color (PNG 120×120, sin alfa) en «Yala/App/Logic/MerchantLogos/MerchantLogos.xcassets/merchant-claude-ai», «merchant-chatgpt-com» y «merchant-grok-com». No hay versiones vectoriales ni monocromas en el repo (el único SVG de Assets es YalaLogo).

## Qué hay que hacer
1. **Ayuda de widgets:** que la vista previa nunca se salga de su caja ni pise la burbuja de la mascota ni «Con tus datos». Preferir que la caja tome el alto real del widget (medir y ajustar) o escalar la vista previa ajustando también su alto reservado; recortar solo como último recurso y sin cortar contenido útil. Revisar TODAS las hojas de ayuda de widgets (tendencia, flujo de caja, presupuestos, registros recientes, barras por día, tortas, tops, gastos por necesidad, pagos planificados, tipo de cambio, sankey), en tamaño pequeño y mediano/grande, en iPhone pequeño y grande, claro y oscuro, con la mascota encendida y apagada, y con texto grande.
2. **Estadísticas:** quitar la sección «Ir a» y sus botones del final de Resumen. Si «ResumenIrA»/«ResumenIrADestino» quedan sin uso, retirarlos junto con sus pruebas si las hay.
3. **«Presupuestos para ti»:** agregar un botón «×» accesible (etiqueta «Descartar propuesta», zona de toque ≥ 44 pt) en la tarjeta de entrada cuando muestra una propuesta. Al tocarlo, posponer esa propuesta con «SugerenciasPospuestas.posponer» (no vuelve hasta el mes siguiente, igual que «Ahora no») y refrescar la tarjeta para que muestre la siguiente propuesta o el texto de siempre. No debe abrir la hoja al tocar la ×.
4. **Logos de IA:** reemplazar los SF Symbols de Claude, ChatGPT y Grok por sus logos reales como silueta monocroma en template (se tiñe bien en claro y oscuro, y respeta «Iconos coloridos» apagado como hoy). Preferir SVG vectorial en «Assets.xcassets»; si partes de los PNG de comercios, deriva la silueta sin deformarla. Siri y el resto de integraciones quedan como están. Uso nominativo: el logo solo identifica al asistente.
5. Para decisiones visuales (caja de la vista previa, × y logos), consulta **Mobbin** como referencia y respeta los tokens de Yala.
6. Pruebas en «YalaTests/Build7Lote1AyudaWidgetsYAjustes/» donde haya lógica pura (alto de la vista previa, descarte de la propuesta). Capturas antes/después en «capturas/2026-12-21-build7-lote1/».

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Compilar una sola vez y correr pruebas filtradas sin recompilar.
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- La lógica de cálculo de los widgets, de la nota de salud y de las propuestas de presupuesto (solo se reutiliza «SugerenciasPospuestas»).
- El botón +, «BotonMas», Personalización, Salud financiera, Grupos y los resúmenes con IA de Estadísticas (van en otros lotes).
- «Yala/App/Models/SessionState.swift» y «Yala/Utils/L10n.swift» (los toca otra sesión en cola): si hace falta una clave nueva, ponla en una tabla .strings propia.
- gateway/, webapp/, Web/, YalaWidgets/.

## Cómo se sabe que está bien
- Ninguna hoja de ayuda de widget muestra la vista previa encima de la burbuja ni de «Con tus datos», con capturas de todas.
- Estadísticas › Resumen ya no muestra «Ir a».
- La × descarta la propuesta y no vuelve hasta el mes siguiente, también tras reiniciar la app.
- Integraciones muestra los logos reales de Claude, ChatGPT y Grok en claro y oscuro.
- Compila limpio y las pruebas relacionadas en verde. Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0

Decidido sin consultar (sesión nocturna; ninguna era vital):

- **Alto de la vista previa:** el natural del widget, sin alto fijo ni recorte. Es el que toma en el Panel.
- **Widgets pequeños con texto grande:** la miniatura topa su letra en `xLarge`, porque esas tarjetas miden 192 pt fijos.
- **«Necesidades» pequeño con cuatro filas:** crece solo dentro de la vista previa. Pide una línea en `NeedTrendWidget.swift`, fuera del `toca:`; en el Panel mide lo de siempre.
- **La × solo sale con una propuesta a la vista,** que hoy solo pasa con la mascota encendida.
- **Logos:** SVG de una fuente de íconos con licencia MIT (lobe-icons), comparados con los PNG de comercios del repo. `IntegracionKind.icono` se queda: Tutoriales lo usa.
- **Texto de VoiceOver de la ×:** en `PresupuestosIAAvisos.strings`, la tabla propia de esa pantalla.
- **«Ir a»:** se retiró también su texto de los 16 idiomas y el caso de prueba que lo fijaba.
