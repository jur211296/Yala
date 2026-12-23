Yala
# Leer bien los PDF de conciliación: texto del PDF, más tiempo y páginas en paralelo
---
card: YAL-707
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Logic/Importar24/EstadoDeCuentaLector.swift, Yala/App/Logic/PDFPageImport.swift, Yala/App/Services/ImageVision/ImageVisionService.swift, Yala/App/Services/ProxyClientFactory.swift, Yala/App/Logic/ImageEntryFlowLogic.swift, Yala/App/Logic/Conciliador/ConciliadorModelo.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorEstadoView.swift, Yala/App/Logic/Importar24/Importar24Texto.swift, Yala/App/Logic/Conciliador/ConciliadorTexto.swift, Yala/Resources/de.lproj/Importar24.strings, Yala/Resources/en-GB.lproj/Importar24.strings, Yala/Resources/en.lproj/Importar24.strings, Yala/Resources/es-419.lproj/Importar24.strings, Yala/Resources/es-AR.lproj/Importar24.strings, Yala/Resources/es-ES.lproj/Importar24.strings, Yala/Resources/es.lproj/Importar24.strings, Yala/Resources/fr.lproj/Importar24.strings, Yala/Resources/it.lproj/Importar24.strings, Yala/Resources/ja.lproj/Importar24.strings, Yala/Resources/nl.lproj/Importar24.strings, Yala/Resources/pl.lproj/Importar24.strings, Yala/Resources/pt-BR.lproj/Importar24.strings, Yala/Resources/pt-PT.lproj/Importar24.strings, Yala/Resources/pt.lproj/Importar24.strings, Yala/Resources/zh-Hans.lproj/Importar24.strings, gateway/src/ai/routes.ts, gateway/src/ai/tasks.ts, gateway/src/ai/handler.ts, gateway/test/ai.conciliacion-pdf.test.ts, YalaTests/ConciliacionPDF/, tickets/done/conciliacion-pdf-lectura.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Si, todo lo que recomiendes»).

**Privacidad (obligatorio):** no uses ni copies estados de cuenta reales, contraseñas de PDF ni datos personales de nadie (comercios, montos, fechas, titulares). Todas las pruebas usan PDF y páginas **sintéticos** con la misma forma: A4 con texto vectorial seleccionable, páginas densas de 60 o más filas, y páginas escaneadas (imagen sin texto).

## Contexto

Al conciliar con un PDF de estado de cuenta de varias páginas, algunas páginas fallan siempre y la app muestra «La página N no se lee bien», aunque el PDF no está escaneado y su texto es digital y seleccionable.

Diagnóstico ya revisado en `origin/2.4`:

- **Se manda la página como foto aunque tenga texto.** `Yala/App/Logic/PDFPageImport.swift` (`open`, `render`) pinta cada página a imagen, y `EstadoDeCuentaLector.abrir` (`Yala/App/Logic/Importar24/EstadoDeCuentaLector.swift`) guarda solo `UIImage`. `ImageVisionService.analyze` (`Yala/App/Services/ImageVision/ImageVisionService.swift`) manda esa imagen a `photo.read`. El texto nativo (`PDFPage.string`) no se usa nunca.
- **Corte a los 20 s.** `ImageVisionService.analyze` crea el cliente con `ProxyClientFactory.makeOpenAI(task: .photoRead)` sin timeout propio, así que usa `ProxyClientFactory.defaultTimeout = 20` (`Yala/App/Services/ProxyClientFactory.swift`). Una página con unas 40 filas tarda unos 15 s; una página densa de unas 60 filas necesita unos 24–27 s y se corta siempre.
- **Páginas en serie.** `EstadoDeCuentaLector.leer(paginas:alEmpezarPagina:)` recorre las páginas una por una, así que un PDF de varias páginas suma los tiempos.
- **Un solo mensaje para todo.** En `EstadoDeCuentaLector.leer`, un timeout termina mostrándose igual que una página ilegible; `ConciliadorEstadoView` (`mensaje(_:)`) y `L10n.Importar24.pagesFailed` («La página %@ no se lee bien», `Importar24.strings`) no distinguen «se agotó el tiempo» de «la página no se puede leer». El conciliador tampoco emite hoy el canario `aiEntryReadFailed` cuando falla una lectura (sí lo hacen la hoja de foto y la de voz).
- **Gateway.** `photo.read` (`gateway/src/ai/routes.ts`) usa `gpt-6-luna` con `reasoningEffort: "low"`, `maxOutputTokens: 6000` y `retries: 0`. `gateway/src/ai/tasks.ts` marca `photo.read` con `requiresImage: true`, y `gateway/src/ai/handler.ts` (`shapeError`) responde 400 «necesita una imagen» si el cuerpo no trae imagen: hoy una petición solo con texto no pasa.
- `EstadoDeCuentaLector` también lo usa «Empieza con tu último mes» (bienvenida, `ImportarUltimoMesView`), que se beneficia del arreglo; no cambies su flujo.

## Qué se pide

### 1. App iOS

1. **Texto nativo del PDF primero.** Al abrir el PDF en el conciliador (y en el lector compartido), extrae el texto de cada página con PDFKit (`PDFPage.string`, después de desbloquear si tenía contraseña; la contraseña sigue sin guardarse ni viajar). Si la página tiene texto digital utilizable (suficientes caracteres y filas con importes; define un criterio simple y pruébalo), manda ese **texto** al gateway en vez de la imagen. Si la página no tiene texto (PDF escaneado) o el texto es pobre, sigue como hoy: imagen de la página + visión. Las fotos o capturas sueltas siguen igual. Conserva el orden de páginas, la herencia de moneda del documento (`PDFPageImport.inheritingDocumentCurrency`) y el tope de 10 páginas por tanda.
2. **Más tiempo solo para estados de cuenta.** La lectura de páginas de estado de cuenta (texto o imagen) usa un timeout propio de **90 s** (entre 60 y 90), sin cambiar `defaultTimeout = 20` de las demás tareas. Pásalo como parámetro a `makeOpenAI`/`analyze` o con un camino propio; no subas el timeout global.
3. **Páginas en paralelo.** Lee **2 o 3 páginas a la vez** (elige 3 si la ráfaga del cubo de visión del gateway, 15 por minuto en Pro, lo permite sin 429; si no, 2), guardando cada resultado en su página para que el orden final y la moneda heredada no cambien. El progreso («Leyendo página X de N») debe avanzar de forma fluida y coherente aunque terminen fuera de orden. Mantén el corte del resto cuando el fallo lo pide (`skipsRemainingReads`, por ejemplo sin conexión o cupo agotado) y no vuelvas a pedir páginas ya leídas (cada página gasta un uso).
4. **Distinguir el motivo del fallo.** Si una página falló porque se agotó el tiempo (o la red tardó demasiado), dilo con un texto propio, por ejemplo «La página 2 tardó demasiado en leerse. Intenta de nuevo.»; si la página de verdad no se puede leer, se queda «La página 2 no se lee bien». Aplica a la pantalla de páginas fallidas y a «nada leído» del conciliador. Textos nuevos en los 16 idiomas (`Importar24.strings`; también `Localizable.strings` de Conciliador solo si hace falta), en español neutro latinoamericano para es-419 y es-AR.
5. **Telemetría.** Cuando falle la lectura de una página en el conciliador o en el lector compartido, emite el canario `aiEntryReadFailed` con `MetricsService.canaryOnce`, usando `ImageEntryFlowLogic.canaryDetail(for:)` y distinguiendo en el detalle el camino (texto o imagen) y si fue timeout, sin incluir contenido del estado de cuenta.
6. **Pruebas unitarias** en la subcarpeta nueva `YalaTests/ConciliacionPDF/`, con PDF sintéticos generados en la prueba (PDFKit): página con texto digital denso de 60+ filas → se manda texto; página escaneada → se manda imagen; PDF con contraseña sintética → se desbloquea y extrae texto; orden de páginas con lecturas en paralelo que terminan fuera de orden; timeout propio de 90 s solo en estados de cuenta; timeout frente a página ilegible en el mensaje; el canario se emite. Si el proyecto de pruebas no recoge carpetas nuevas solo, agrégala.

### 2. Gateway (contrato con iOS)

1. Permite leer estados de cuenta **por texto nativo** en contrato con iOS: una tarea nueva (por ejemplo `statement.read`, en el mismo cubo de visión) o aceptar en `photo.read` un cuerpo sin imagen solo cuando venga marcado como estado de cuenta en texto. Elige la opción más compatible con las versiones instaladas (las apps viejas siguen mandando imagen a `photo.read` y no deben cambiar). Mismo formato de respuesta (`VisionResponse`) y mismas reglas de extracción que la foto.
2. Para estados de cuenta (texto, y también imagen de páginas de estado de cuenta si se puede distinguir sin afectar a las fotos sueltas), sube `maxOutputTokens` a **10 000–12 000**, para que páginas de 70–90 filas no se corten, y pon **`retries: 1`** ante red, 429 o 5xx.
3. Pruebas del gateway en `gateway/test/`: texto sin imagen aceptado por el camino nuevo, imagen sigue igual, topes y reintento.
4. **No despliegues** el gateway.

Al terminar, deja la nota en `tickets/done/conciliacion-pdf-lectura.md`.

## Qué NO hay que tocar

- El modelo de `photo.read` (el cambio de modelo, si conviene, sale del benchmark de la sesión siguiente).
- El timeout global de 20 s de las demás tareas de IA.
- La fila «Ciclo» de «Conciliar con tu banco» y el cruce de correo con gastos de grupo (van en otra sesión).
- `webapp/` y `Web/`.
- Nada de estados de cuenta reales ni datos personales en pruebas, fixtures, commits o PR.

## Cómo se sabe que está bien

Un PDF sintético de estado de cuenta con texto digital y una página densa de 60+ filas se lee completo: las páginas con texto viajan como texto, se leen de a 2–3 en paralelo, en orden, y ninguna se corta a los 20 s. Un PDF escaneado sintético sigue leyéndose por imagen. Cuando una página se agota por tiempo, el mensaje lo dice; cuando no se puede leer, dice que no se lee bien. El gateway acepta el texto nativo de estados de cuenta, con tope de salida de 10 000–12 000 y un reintento. Pruebas nuevas de iOS y del gateway en verde y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Si un PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques. No esperes el CI ni el merge de ningún PR ajeno.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. En el cierre, deja escrito de forma explícita: **«Una vez mergeado el PR a `2.4`, Dan debe desplegar `gateway/` a producción; hasta ese despliegue, la lectura por texto nativo no funciona en producción.»** y qué contrato exacto quedó (tarea nueva o marca en `photo.read`). Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en la sesión (modo semi). Ninguna era vital.

**D1 · ¿Tarea nueva o marca en `photo.read`?** → Tarea nueva `statement.read`, en el cubo de visión. Las versiones instaladas no cambian, y texto e imagen de un estado de cuenta comparten tope y reintento.

**D2 · ¿Qué texto se manda?** → El de PDFKit con las filas reconstruidas por posición. `PDFPage.string` a secas deja iguales un cargo y un abono (medido con un PDF inventado).

**D3 · ¿Cuándo sirve el texto?** → Con tres filas o más que tengan importe y palabras, y que sean mayoría entre las que tienen importe. Si no, imagen.

**D4 · ¿Dos o tres páginas a la vez?** → Tres. Una tanda son 10 páginas como mucho y la ráfaga de Pro es 15 por minuto.

**D5 · ¿Qué pasa si la app llega antes que el despliegue del gateway?** → El texto recibe un 400 que no gasta y la página se lee por su imagen.

**D6 · ¿«Intenta de nuevo» sin botón para hacerlo?** → En «nada leído» por tiempo, el conciliador ofrece «Intentar de nuevo» y deja «Elegir otro archivo» debajo.

**D7 · Archivos fuera de `toca:`** → La semilla y las pruebas de interfaz del conciliador, dos pruebas viejas que fijaban la lectura en serie y el número de tareas, y el nombre de la tarea en el panel. Ninguna otra sesión los toca.
