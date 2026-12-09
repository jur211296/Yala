Yala
# Tutoriales y guías 2.4 (parte 3 de 3): hoja «?» para pedirle cosas a Yala IA y guías que no se repiten en el segundo teléfono
---
toca: Yala/App/Views/Chat/ChatSheetView.swift, Yala/App/Views/Chat/ComoPedir24/, Yala/App/Logic/ComoPedir24/, Yala/App/Logic/ReturningUserBeginnerTips.swift, Yala/App/Tips/PlaceGuide.swift, Yala/App/Views/Settings/TutorialsListView.swift, YalaTests/ReturningUserBeginnerTipsTests.swift, YalaTests/ComoPedir24/, YalaUITests/ComoPedir24/, capturas/2026-12-08-tutoriales-2-4-parte-3/, tickets/backlog/2026-12-07-maquetas-tutoriales-2-4.md, tickets/done/2026-12-08-tutoriales-2-4-parte-3.md, Yala/Resources/de en-GB en es-419 es-AR es-ES es fr it ja nl pl pt-BR pt-PT pt zh-Hans.lproj/ComoPedir24.strings
esfuerzo: high
cierre: cierra-sola
card: tablero-yala-ia-guia-con-ejemplos-de-como-pedirl-o751
depende: Yala/integraciones-2-4-parte-2-guias-de-pasos-exactos, Yala/tutoriales-y-guias-2-4-parte-1-biblioteca
---

Pedido de Jürgen (8-dic, 07:16 Lima, t2320u): aprobó la maqueta de Tutoriales y guías con las opciones recomendadas, con la condición de que sigan la línea de las guías de Integraciones. Esta sesión construye **la hoja «Cómo pedirle cosas» de Yala IA** y **que el segundo teléfono no repita las guías**. Es la parte 3 de 3 y va después de la parte 1 (que deja la biblioteca y reescribe las guías de pantalla que aquí se miden) y de las guías de Integraciones.

Cards (enlázalas al PR): `tablero-yala-ia-guia-con-ejemplos-de-como-pedirl-o751` (la de arriba), `tablero-las-guias-coach-marks-ya-vistas-no-se-re-kags` y `tablero-guardar-primeros-pasos-completado-en-la-vb5f` (esta última queda cubierta solo por la opción **S2**, que se deduce de los datos; **S1, guardarlo en la cuenta, no se eligió**: comenta la card diciéndolo y no la cierres como hecha del todo).

## Lo que Jürgen eligió (no lo cambies ni lo reinterpretes)
Artifact https://claude.ai/artifact/V7gSLPi6YCgfw227PtvkDi (fuente `docs/propuestas/tutoriales-2-4/index.html`, en `origin/2.4`) y ticket `tickets/backlog/2026-12-07-maquetas-tutoriales-2-4.md` (léelo entero: tiene el detalle de lo que se construye, los criterios y las pruebas). Jürgen dijo el 8-dic (07:16 Lima, t2320u): «En tutoriales y guías lo veo bien. Solo que sigan la línea de lo que usaremos como tutoriales en la parte de integraciones, encola». Se toman las **opciones recomendadas** de «Elegir»:
1. **Formato A1:** guía encima de tu app (la guía de foco sobre las pantallas reales).
2. **Biblioteca L2:** lista completa de 15, con 6 esenciales.
3. **Importar el último estado de cuenta, I1 con I3 de respaldo:** paso propio al terminar la bienvenida, y aviso en el Panel vacío si no lo tiene a mano.
4. **Guía de Yala IA, G1:** hoja «?» en el chat.
5. **Segundo teléfono, S2:** las guías y Primeros pasos se deducen de los datos.

## Condición de Jürgen: la misma línea que las guías de Integraciones (manda sobre la maqueta)
Los tutoriales y guías tienen que seguir **el mismo patrón, estilo y componentes** que las guías de Integraciones: **«‹ Atrás» y «Siguiente ›»** siempre visibles, **pasos exactos** (el nombre exacto de cada botón y menú, y en qué app se hace), **palabras simples**, el **mismo encabezado** («Salir» que guarda el avance, el nombre, «x de n» y las rayitas que saltan a un paso ya visto), **la celebración** al hacer lo que se enseñaba y el botón **«¿Tienes problemas?»** que lleva a la guía de la web.
- Este encargo **depende** de `Yala/integraciones-2-4-parte-2-guias-de-pasos-exactos`, que construye ese componente en `Yala/App/Views/Settings/IntegracionesGuia/` y `Yala/App/Logic/IntegracionesGuia/`. **Antes de escribir nada, lee en `origin/2.4` lo que dejó esa parte** (componente, estilo, textos y tabla de direcciones de la web) y **reutilízalo**: no hagas un componente paralelo ni otro estilo. Si necesita un cambio, que sea **solo aditivo** (algo nuevo que no altere lo que ya usa Integraciones) y dentro de esas dos carpetas; si no se puede aditivo, `BLOQUEANTE:` con el cambio propuesto. Si esa parte no llegó a mergearse, `BLOQUEANTE:`.
- **Si algo de la maqueta de tutoriales choca con el patrón de Integraciones, gana Integraciones.** Anota cada choque y cómo lo resolviste en «Decidido sin consultar». Choque ya visible: la maqueta recomienda la guía de foco sobre las pantallas reales (coach marks) con «1 de 3», «2 de 3»; **se mantiene** donde el paso ocurre dentro de Yala (señalar dónde tocar), pero lleva el encabezado y los botones Atrás y Siguiente del componente de Integraciones y su celebración; donde el paso ocurre **fuera** de Yala (Gmail, Atajos), usa las pantallas de paso del componente de Integraciones.
- No toques `Yala/App/DesignSystem/StepGuide.swift`. Las pantallas viejas de las guías de Integraciones ya las reemplazó esa parte; no las toques salvo lo aditivo de arriba.

## Diseño primero y voz de marca
Jürgen quiere que se vea como el resto de Yala y que sea claro e intuitivo, con **palabras simples, siempre**. Antes de escribir lógica, deja el diseño resuelto y revisado en pantalla. Reutiliza los componentes, espaciados, tipografías, íconos y colores que la app ya usa (los de las guías de Integraciones y los de Primeros pasos); no metas colores nuevos. Compara cada pantalla con la maqueta, con las guías de Integraciones y con las pantallas vecinas. Revisa claro y oscuro, letra grande hasta AX5, iPhone SE y Pro Max, VoiceOver (la historia no avanza sola con VoiceOver ni con Reducir movimiento, como hoy), toques de 44 pt, idiomas largos y los estados (vacío, hecho, a medias, error, sin Pro, sin conexión). Corrige lo que se vea apretado o distinto antes de seguir.
Todo texto sigue `docs/planning/BRAND-VOICE.md` (§2.1 a 2.4, §4.4, **§8 frases prohibidas**: nada de «Debes» / «Tienes que», «Es fácil» / «Es simple», «transacción»; «registro» o «gasto» y no «movimiento» para lo que la persona anota; «moneda» y no «divisa»; §10 lista de comprobación) y `docs/glosario.md` (`grep -i <término>`, no entero). Palabras simples; si una palabra solo la conoce quien usa Yala, explícala la primera vez. **Nunca «Me trabé» ni «trabe»**: el botón de ayuda es «¿Tienes problemas?». **Solo felicita lo hecho de verdad.** Capturas **antes** (la app de hoy) y **después** (claro y oscuro) en la carpeta de capturas de este encargo; van en el artifact del cierre como antes y después.
No inventes decisiones: lo elegido está arriba; lo demás, con la opción recomendada del ticket, anotado en «Decidido sin consultar».
## Qué se construye (parte 3; sigue el ticket, secciones «3. Yala IA» y «4. Segundo teléfono»)
- **Hoja «Cómo pedirle cosas» (G1):** un botón «?» arriba del chat abre una hoja con tres pestañas, **Anotar · Preguntar · Crear**. Cada una con «Así funciona mejor» (ejemplos que se tocan) y «Mejor evita» (con el porqué: «Guárdalo por ahí» no dice cuánto ni en qué). Tocar un ejemplo lo **escribe en el campo sin enviarlo**; la persona lo cambia y lo envía. Sin Pro, la hoja se lee igual y enviar abre la oferta de Pro. Sin conexión, el mensaje queda escrito. Estilo de la hoja: el de las hojas de ayuda de Integraciones (el «?» y «¿Tienes problemas?»), con voz de marca y palabras simples. La fila «Cómo pedirle cosas a Yala IA» de la biblioteca (parte 1) abre esta misma hoja: conéctala en `TutorialsListView.swift`.
- **Segundo teléfono (S2):** quien entra en otro teléfono con datos no vuelve a ver ninguna guía de pantalla ni Primeros pasos, tampoco mientras bajan los datos. **Primero mide por qué** volvieron «Arma tu Panel», «Tus gráficas viven en Más» y la guía de Ajustes el 13-nov (¿la guía sale antes de que lleguen los datos? ¿falta alguna marca de las guías de 2.3?), dilo en el cierre, y luego amplía `ReturningUserBeginnerTips` a todas las marcas, incluidas las de `PlaceGuide` de cada paso (incluidas las guías nuevas de la parte 1). Sin datos (cuenta vacía), se ven como alguien nuevo: eso es S1 y queda fuera.
- **No se hace** G2 (que Yala responda a un mensaje vago con el ejemplo bien dicho): es un cambio de la instrucción de la IA en el servidor; card aparte si se quiere, y lo despliega Dan.
- Textos en `ComoPedir24.strings` en los 16 idiomas.

## Criterios de aceptación
Los 8, 9 y 10 del ticket (en Yala IA, «?» abre la hoja y tocar un ejemplo lo escribe sin enviarlo; en un segundo teléfono con datos no sale ninguna guía de pantalla ni Primeros pasos, tampoco mientras bajan los datos; claro y oscuro, AX5 y VoiceOver), más el estilo y la voz de marca de arriba.

## Pruebas
Unit: `ReturningUserBeginnerTips` con todas las marcas y con la restauración a medias. XCUITest en `YalaUITests/ComoPedir24/`: la hoja de Yala IA y el segundo teléfono con `-uitest-adopted-cloud-storage` más datos (sin tocar `UITestHooks.swift`). iPhone 14 por DeviceMCP (no bloquea el merge): solo mirar pantallas; nunca cerrar sesión ni restaurar.

## Qué NO hay que tocar
Nada fuera del `toca:`: ni `StepGuide.swift`, ni el servidor, ni `Localizable.strings`, ni `UITestHooks.swift`, ni `Web/`.

## Cómo trabajar
- Base: la rama `2.4`. Worktree propio desde `origin/2.4` y PR contra `2.4`. Antes de las pruebas finales, mira si hay otro PR de 2.4 todavía en CI; si lo hay, espera a que entre y rebasa una sola vez sobre `origin/2.4` con el simulador apagado; si ese CI falla, no esperes: rebasa con lo que haya y sigue. Al terminar, deja el PR en cola de auto-merge y cierra **sin esperar al CI**. Commits y PR van **sin firma de IA**.
- Simuladores permitidos (límite: 2 en la Max, 1 en la Mini). Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar y capturar, apagarlo. Antes de compilar mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- **iPhone 14 (si lo usas, por DeviceMCP):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos que ya existan. Todo dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre. Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Si está ocupado («el iPhone 14 está ocupado por …»), sigue con el simulador; no reintentes en bucle.
- El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- **Ningún despliegue** (CloudKit, Supabase, Worker, gateway): lo hace Dan. Si lo construido necesita un cambio de servidor o de esquema de CloudKit, déjalo escrito y listo (código, pruebas y una nota «Para Dan» en el ticket y en el cierre), sin desplegarlo, y haz que la app funcione sin él.
- Presupuesto de pruebas de interfaz: corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue. Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint. Ninguna espera de más de 3 min sin escribir avance.
- Si creas algún secreto en el Llavero, pásalo a 1Password antes de cerrar (no se espera ninguno).
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». **No inventes decisiones de producto**: lo que Jürgen ya eligió está arriba; lo demás, con la opción recomendada del artifact o del ticket.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. No toques nada fuera de la lista.
- Nada de Markdown como entregable para Jürgen: el cierre es un artifact visual.

## Cierre
- Un solo PR. Informe de cierre como **artifact visual de Claude**, en lenguaje de usuario, con el antes y el después (las capturas), lo que cambia para quien usa Yala, y el link al PR. Secciones **«Saltado o asumido sin preguntar»** y **«Decidido sin consultar»**, cada una con motivo o «Nada». Lista los datos `PRUEBA-…` si tocaste el iPhone 14, y lo que quede «Para Dan».
- Auto-merge al cerrar, sin esperar al CI. Comenta las cards con `tablero comentar` y muévelas según el cierre; la card de arriba pasa a «in qa» a nombre de Jürgen con el link del artifact del cierre.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Base 2.4 o 2.3.1?** → `origin/2.4`, PR contra `2.4`.
Por qué: el encargo lo pide y `2.4` existe otra vez con las dos partes de las que depende ya mergeadas. Alternativa descartada: 2.3.1 (lo que dice el CLAUDE.md del 6-dic), no tiene la biblioteca ni las guías de Integraciones.

**D2 · Estilo de la hoja «Cómo pedirle cosas»** → el de la hoja «?» de Integraciones (`IntegracionesAyudaSheet`): hoja con barra, título en línea, «Listo» a la derecha, media/grande, y «¿Tienes problemas?» al pie con la hoja de los tutoriales (`Tutorial24ProblemasSheet(.yalaIA)`). Pestañas con `GenericSegmentedPill`.
Por qué: el encargo pide la línea de Integraciones; no es una guía por pasos, es una hoja de ayuda. Alternativa descartada: el marco de pasos (Salir, x de n): no hay pasos.

**D3 · Tocar un ejemplo desde la biblioteca (no hay campo)** → con Pro abre Yala IA con el ejemplo escrito sin enviarlo, pasando antes por la presentación o el permiso si faltan (mismo orden que el botón del Panel); sin Pro, la oferta de Pro.
Por qué: «sin Pro, enviar abre la oferta» y «abre esta misma hoja». La presentación se lanza con `launcher: .panel` (el enum de telemetría está fuera del `toca:`).

**D4 · La hoja en la prueba de cortesía de Primeros pasos** → no lleva «?».
Por qué: esa prueba solo apunta; Preguntar y Crear enseñarían lo que allí no se puede.

**D5 · La fila de la biblioteca** → deja de decir «Pronto» y dice «Nuevo» / «Hecho» desde `TutorialsListView` (sin tocar `Tutorial24.swift`, fuera del `toca:`).

**D6 · Por qué volvieron las guías el 13-nov (medido en código y en `docs/qa/recorrido-bienvenida-2026-11-13`, E01)** → no faltaba ninguna marca de esas tres: la restauración de iCloud con datos pero sin el resumen completo pasa por las tres preguntas y termina como **alta nueva** (`ContentView.onboardingCover` → `.freshInstall`), así que no apunta la vuelta y marca la instalación como nueva: sale Primeros pasos y «Arma tu Panel». La guía de Ajustes ya no existe (se retiró el 20-nov). Además, con la vuelta apuntada las guías salían mientras bajaban los datos.
Decidido: (a) ampliar las marcas (faltaban 4 guías: `accountForm`, `categoriesSettings`, `tagsSettings`, `favoritesManage`); (b) mientras se espera a los datos, las guías quedan apartadas desde el primer momento y vuelven si la cuenta llega vacía (al terminar la primera bajada de la nube, o a 60 s en iCloud, o a los 7 días); (c) deducir del dato el camino del 13-nov **sin tocar `ContentView`**: en una instalación nueva de 2.3, un registro creado antes del primer arranque de Yala en este teléfono (`reviewFirstLaunchDate`) solo puede venir de otro teléfono.
Alternativa descartada: arreglar `ContentView` (una línea), fuera del `toca:`; se deja escrita como propuesta.

**D7 · TipKit y las presentaciones de función (Grupos, Yala IA)** → fuera: no son guías de pantalla y la de Yala IA lleva el permiso de datos.

**D8 · Capturas «antes»** → las de «hoy» de la maqueta (`docs/propuestas/tutoriales-2-4/img/hoy-*.jpg`) más la de la biblioteca de la parte 1 sacada en el simulador.
