Yala
# Lote 2.3.1: Estadísticas sin leer todo el historial, el asistente de presupuesto desde Ajustes y el glosario a salvo al regenerarse
---
toca: Yala/App/ViewModels/StatisticsViewModel.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, Yala/App/Models/StatisticsContext.swift, Yala/App/Views/Statistics/, Yala/App/Views/Settings/BudgetsFavoritesSettingsView.swift, Yala/App/ViewModels/BudgetsFavoritesSettingsViewModel.swift, scripts/glosario.py, docs/glosario.md, YalaTests/LoteAjustes231/, YalaUITests/LoteAjustes231/, capturas/2026-12-07-lote-ajustes-2-3-1/, tickets/backlog/2026-12-07-lote-ajustes-2-3-1.md, tickets/done/2026-12-07-lote-ajustes-2-3-1.md
esfuerzo: high
cierre: cierra-sola
card: tablero-con-mucho-historial-abrir-estadisticas-p-yz3d
---

Pedido de Jürgen (7-dic, 13:53 Lima): «encolamos esos ajustes de una vez antes del barrido? aplazamos lanzamiento a mañana». Son tres hallazgos de los cierres de hoy. Van en un solo PR, antes de `Yala/barrido-qa-2-3-1-final`. Cards: `tablero-con-mucho-historial-abrir-estadisticas-p-yz3d`, `tablero-crear-un-presupuesto-desde-ajustes-presu-sk5c` y `tablero-regenerar-el-glosario-del-repo-borra-108-r8vq`. Enlaza las tres al PR.

Antes de empezar, busca en `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` el texto original de cada hallazgo, con su sesión y su PR, y revisa en `git log origin/2.3.1` que no estén ya resueltos. Si alguno ya está, coméntalo en su card y pásala a done.

## 1. Estadísticas no debe leer todo el historial de una vez (prioridad alta)
Al abrir Estadísticas, la app lee el historial completo de una sola vez, la misma lectura que colgaba el Panel en producción. Mide primero cuánto tarda y cuánto bloquea el hilo principal, con un historial grande y realista en el simulador. Después aplica el mismo patrón con el que se arregló el Panel: busca su PR en el `git log` y reutiliza su forma de leer por partes, fuera del hilo principal o con lo que ya esté calculado. Mide otra vez y pon los números de antes y después en el cierre. Agrega una prueba que caiga si vuelve la lectura completa en el hilo principal. Los totales y gráficos deben dar exactamente lo mismo que antes, y una prueba tiene que comparar los dos resultados.

## 2. Ajustes › Presupuestos debe abrir el asistente nuevo
Hoy, crear un presupuesto desde Ajustes, en Presupuestos, abre el formulario largo. Desde Planificación ya se abre el asistente nuevo (`Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/`). Haz que Ajustes abra el mismo asistente, sin tocar el asistente por dentro, porque no está en el `toca:`. Editar un presupuesto que ya existe sigue como está. Agrega una prueba de interfaz y las capturas de antes y después.

## 3. Glosario a salvo al regenerarse
Si hoy se corre `scripts/glosario.py` para regenerar `docs/glosario.md`, se borran 108 de sus 177 términos. Arregla el script para que nunca pierda términos que ya existen: que una, no reemplace, o que se niegue a escribir si borraría términos, con un mensaje claro. Pruébalo regenerando sobre el glosario actual: tiene que quedar con los 177 términos o más, sin cambiar las definiciones. No reescribas el glosario a mano.

## Reglas
- Trabaja en un worktree propio desde `origin/2.3.1` y abre el PR contra `2.3.1` con auto-merge. Cierra apenas el PR queda abierto con el CI en marcha, sin esperar el verde. Commits y PR van sin firma de IA.
- Pruebas en Yala Dev y simulador, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El teléfono personal de Jürgen no se usa nunca. En el iPhone 14 de QA no toques datos reales ni actualices TestFlight. Tienes permiso para un segundo simulador o el iPhone 14 por DeviceMCP, con un tope de 2 simuladores en la Max y 1 en la Mini.
- Ningún despliegue.
- No te saltes pasos. Lo menor y reversible lo decides tú y lo anotas. Si algo necesita tocar fuera del `toca:`, avisa con `BLOQUEANTE:`.
- Ticket en `tickets/backlog/2026-12-07-lote-ajustes-2-3-1.md`, con una sección por punto. Pasa a `tickets/done/` al cerrar.
- Informe como artifact visual de Claude, en lenguaje de usuario: qué cambia para quien usa Yala, los números de Estadísticas y las capturas.
- Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas por la sesión (modo semi): lo menor y reversible lo decide la sesión. Se discuten en el PR.

**Hechos medidos antes de decidir (7-dic, árbol `origin/2.3.1` en 54e4fa722):**
- El texto original de los tres hallazgos no está en la bandeja (`hallazgos.py leer --todos`, `~/Claude/flota/hallazgos/*.jsonl`) ni en los cuerpos de los PR del 6 y 7-dic: me guío por el contexto de cada card.
- Estadísticas ya **no** lee los movimientos de una vez al entrar: desde tirones 2.3.1 · 8 (PR #1352, 6-dic) la entrada carga una sola vez y por tramos de 750 que ceden (`DetailContainerView.scheduleRecalculation` → `loadDataInSlices`), y lo fija `Tirones231Lote8CableadoTests.estadisticas_cargaPorTramosYProyeccionAparte`. Lo que dice lo contrario es un comentario viejo de `DetailContainerViewModel.bindContext` («Estadísticas sigue con `setContext`, que lee de una vez») y el encargo 07 de `docs/rendimiento-2-3-1/verificacion/`, escrito antes del lote 8.
- Lo que sí recorre el historial entero de una vez en el hilo principal es la **pasada de cálculo** (`StatisticsRecalculation.runInSteps`): cuatro tramos (Registros, Tendencias, proyección, Resumen), y cada uno sin ceder por dentro salvo la proyección. Medido en el iPhone 14 tras el lote 8: entrar en Resumen congela 1.122 ms.
- `scripts/glosario.py --dry-run` hoy deja 53 términos de 177: el listón de repetición escala con el corpus (`round(155/40) = 4` frente a 2 cuando se generó con 94 decisiones) y la regeneración reemplaza el bloque entero.
- Ajustes › Presupuestos presenta `BudgetEditorView(budget: nil)` para crear; Planificación y Resumen presentan `NuevoPresupuestoHoja` con un `AsistentePresupuestoEstado` que vive en quien presenta.

**D1 · ¿Qué se arregla en Estadísticas si la lectura ya va por tramos?** → Medir primero en el simulador (semilla de volumen, 3.100 registros) cuánto pesa cada tramo de la entrada; el arreglo va al tramo más largo de la pasada, con la misma forma del Panel (`CesionDelHilo`, ceder por trozos o reusar lo ya calculado), sin cambiar ninguna cifra. La card se comenta con lo de la lectura y no se cierra como «ya estaba».
Por qué: el objetivo de Jürgen es que Estadísticas no trabe con mucho historial; lo que traba hoy es el cálculo, no la lectura. Alternativa descartada: cerrar la card como resuelta (la pantalla sigue congelando más de 1 s).

**D2 · ¿Qué prueba cae si vuelve la lectura completa?** → Una prueba de comportamiento en `YalaTests/LoteAjustes231/`: con más de un tramo de movimientos, la entrada lee en más de un tramo y el hilo principal atiende otro trabajo entre medias; más un barrido del código de `Yala/App/Views/Statistics/` que prohíbe `setContext(`/`loadData(` del contenedor. Y una prueba de paridad que compara totales y gráficas de la pasada nueva contra la de una vez sobre el mismo historial.
Por qué: un barrido de texto solo se puede esquivar con otro nombre; el comportamiento no. Alternativa descartada: umbral de milisegundos (depende de la máquina y del CI).

**D3 · Ajustes › Presupuestos, período del asistente** → Mensual (`.monthly`, el valor por defecto del asistente): Ajustes no tiene pestaña de período. Editar sigue en el formulario. El límite del plan gratuito sigue pasando por `requestCreate`.
Por qué: es lo que haría el asistente sin contexto. Alternativa descartada: preguntar el período antes (añade un paso que Planificación no tiene).

**D4 · Glosario: unir o negarse** → Unir: los términos que ya están en el bloque generado se quedan con su línea tal cual (no se reescriben); los nuevos se añaden; y, además, el script se niega a escribir con un mensaje claro si el resultado tuviera menos términos que el fichero (red por si la unión falla). La parte manual no se toca.
Por qué: es la opción que no pierde nada y no obliga a nadie a regenerar a mano. Alternativa descartada: solo negarse (el glosario no podría crecer nunca mientras el listón suba).

**D5 · Decisión pendiente del aviso del banco (12:59)** → No se incorpora en este lote: la ejecuta la sesión de la Mini (`movimiento-banco-perdido-bandeja-2-3-1`), que es la que la cumple. Se dice en el cierre.

**D6 · Comentario viejo de `DetailContainerViewModel`** → No se toca (fuera del `toca:`); va a «Encontrado» del cierre.
