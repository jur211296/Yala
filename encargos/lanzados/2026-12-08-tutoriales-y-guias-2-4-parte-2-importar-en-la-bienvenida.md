Yala
# Tutoriales y guías 2.4 (parte 2 de 3): importar el último estado de cuenta al terminar la bienvenida
---
toca: Yala/App/Views/Onboarding/WelcomeFlowContainer.swift, Yala/App/Views/Onboarding/Importar24/, Yala/App/Logic/Importar24/, Yala/App/Logic/PDFPageImport.swift, Yala/App/Models/SetupChecklistManager.swift, Yala/App/Views/Panel/PanelView.swift, YalaTests/PDFPageImportTests.swift, YalaTests/SetupChecklistManagerTests.swift, YalaTests/Importar24/, YalaUITests/Importar24/, capturas/2026-12-08-tutoriales-2-4-parte-2/, tickets/backlog/pdf-statement-pages-without-currency-pick-no-account.md, tickets/done/pdf-statement-pages-without-currency-pick-no-account.md, tickets/done/2026-12-08-tutoriales-2-4-parte-2.md, Yala/Resources/de en-GB en es-419 es-AR es-ES es fr it ja nl pl pt-BR pt-PT pt zh-Hans.lproj/Importar24.strings
esfuerzo: high
cierre: cierra-sola
card: tablero-bienvenida-proponer-importar-el-ultimo-e-36m1
depende: Yala/integraciones-2-4-parte-2-guias-de-pasos-exactos
---

Pedido de Jürgen (8-dic, 07:16 Lima, t2320u): aprobó la maqueta de Tutoriales y guías con las opciones recomendadas, con la condición de que sigan la línea de las guías de Integraciones. Esta sesión construye **«importar el último estado de cuenta» en la bienvenida**. Es la parte 2 de 3. No depende de la parte 1 (otros archivos), pero sí de las guías de Integraciones, por el estilo.

Card: `tablero-bienvenida-proponer-importar-el-ultimo-e-36m1`. Enlázala al PR.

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
## Qué se construye (parte 2; sigue el ticket, sección «2. Bienvenida»)
- Al terminar la bienvenida, una pantalla **«Empieza con tu último mes»** con dos tarjetas, «PDF del banco» (también con contraseña) y «Excel o CSV», y dos salidas: «No lo tengo a mano» y «Empezar en blanco». Es un paso del recorrido de la bienvenida: usa su encabezado y sus botones, y del componente de Integraciones el estilo de los pasos, el «Atrás» y la celebración al terminar (solo cuando de verdad se leyó algo).
- Lee el archivo («Leyendo 3 páginas», «Leí 41 registros») y enseña **«Esto leí»**: arriba, «Creamos tu cuenta: BCP Ahorros ••4821 · S/ 3,482.60, saldo al 30 de noviembre según tu banco», y debajo los registros por día, ya marcados. «Guardar los N» o «Mejor a la Bandeja, los reviso después». Reusa la lectura de hoy (`PDFPageImport`, la lectura de imagen, la importación de CSV y Excel) y la lista «Esto leí»; **no dupliques** la lectura (el conciliador de 2.4 la usará después y no está en cola: déjala reutilizable y dilo en el cierre).
- Crea la cuenta con el saldo del extracto (`InitialBalanceService`) y da por hecho `SetupStepID.firstAccount`: llega al Panel con su mes real y Primeros pasos queda en «2 de 7».
- «No lo tengo a mano» abre una hoja con dónde buscarlo en su banco y dos botones: «Recuérdamelo mañana» (deja el aviso **I3** en el Panel vacío: «¿Traes tu último estado de cuenta?», que desaparece con el primer registro) y «Empezar registrando a mano».
- **Errores** (voz de marca §4.4, nada que asuste): PDF con contraseña (la hoja de contraseña y el texto de ayuda de hoy) y página ilegible («Leí 28 de las páginas 1 y 2» · «Seguir con los 28» o «Subir otra vez la página 3»).
- **Sin Pro:** leer PDF usa IA; la primera lectura va de regalo (`FeatureGateService.enableSetupTrial(for: .imageInput)`, como la prueba de Primeros pasos) y Excel o CSV siempre son gratis. El estado de cuenta no se guarda.
- **Antes**, el ticket `pdf-statement-pages-without-currency-pick-no-account` (heredar la moneda entre páginas).
- Los estados de cuenta de las pruebas son **inventados**: nunca uses ni copies uno real, y nada de correo o estado de cuenta de banco de Jürgen.
- Textos en `Importar24.strings` en los 16 idiomas.

## Criterios de aceptación
Los 5, 6, 7 y 10 del ticket (un PDF de ejemplo de 3 páginas termina en el Panel con la cuenta creada con su saldo, los registros guardados o en la Bandeja y Primeros pasos en 2 de 7; «No lo tengo a mano» › «Recuérdamelo mañana» deja el aviso en el Panel vacío; PDF con contraseña e ilegible como en la maqueta; sin Pro la primera lectura funciona y la segunda abre la oferta, Excel y CSV siempre; claro y oscuro, AX5 y VoiceOver), más el estilo y la voz de marca de arriba.

## Pruebas
Unit en `YalaTests/Importar24/`: el paso de importar (cuenta creada, saldo, paso 1 hecho), herencia de moneda entre páginas, errores. XCUITest en `YalaUITests/Importar24/` con un PDF de ejemplo inventado o filas leídas sembradas, sin IA (archivos nuevos en `Yala/App/Logic/Importar24/`; no toques `UITestHooks.swift`). iPhone 14 por DeviceMCP (no bloquea el merge): solo con un PDF **inventado**, sin crear datos en la cuenta real que no borres antes de cerrar (`PRUEBA-…`).

## Qué NO hay que tocar
Nada fuera del `toca:`: ni `StepGuide.swift`, ni el esquema de CloudKit, ni `Localizable.strings`, ni `UITestHooks.swift`, ni `Web/`.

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

**D1 · ¿Base de la rama?** → `origin/2.4` (existe y ya trae las guías de Integraciones parte 2, PR #1400). La rama nació de `origin/2.3.1` y se reapuntó antes de tocar nada.
Por qué: el encargo pide 2.4 y su dependencia está ahí. Alternativa descartada: 2.3.1 (no tiene el componente de Integraciones).

**D2 · ¿Dónde vive el paso «Empieza con tu último mes»?** → Lo abre el Panel (en el `toca:`) como pantalla completa al llegar justo después de la bienvenida: Primeros pasos en el paso 1, sin cuentas ni registros, una sola vez.
Por qué: la bienvenida de una persona nueva termina en `WelcomeConversationView` → `ContentView.onboardingCover`, los dos fuera del `toca:`; `WelcomeFlowContainer` es el elector del principio, no el final. Alternativa descartada: tocar `ContentView`/`WelcomeConversationView` (fuera del `toca:`; queda como mejora posible en el cierre).

**D3 · ¿Qué encabezado y botones?** → Los de las guías de Integraciones: «Salir», título, «x de 3», rayitas que saltan a un paso visto, «‹ Atrás» y «Siguiente ›» siempre abajo, «¿Tienes problemas?» y confeti solo al guardar algo leído.
Por qué: el encargo dice que si la maqueta choca con Integraciones, gana Integraciones. Alternativa descartada: los segmentos y el degradado del Welcome.

**D4 · El servidor no devuelve banco, últimos 4 ni saldo del estado de cuenta (la respuesta de `photo.read` solo trae movimientos).** → La tarjeta «Creamos tu cuenta» propone nombre y tipo y deja escribir el saldo final que dice el estado de cuenta (opcional). Nota «Para Dan» con los campos que haría falta que devuelva la lectura.
Por qué: el encargo pide que la app funcione sin el cambio de servidor; `ImageVisionService` y el gateway están fuera del `toca:`. Alternativa descartada: inventar el saldo sumando movimientos (no es el saldo del banco).

**D5 · ¿Saldo inicial?** → Saldo escrito − suma de los registros guardados (o de los mandados a la Bandeja), para que el saldo de la cuenta quede igual al del banco cuando todo esté aprobado.
Por qué: el saldo del estado de cuenta es el del final del período. Alternativa descartada: usar el saldo como inicial (contaría dos veces los movimientos).

**D6 · Excel o CSV** → La importación de hoy (`TransactionCSVImportService`, formato de Yala), a la cuenta nueva; «Esto leí» enseña sus filas por día y solo ofrece «Guardar los N» (la importación de tablas no pasa por la Bandeja).
Por qué: reusar sin duplicar; el importador escribe registros, no borradores. Alternativa descartada: convertir filas en borradores (una segunda lectura de tablas).

**D7 · «Leí 41 registros» y luego Primeros pasos en «2 de 7»** → Los registros importados no cuentan para «Aprende a registrar»: `SetupChecklistManager` guarda cuántos entraron por la importación y el paso 2 se da por hecho solo con uno más.
Por qué: el criterio 5 pide «2 de 7» con registros guardados. Alternativa descartada: dejar que la detección automática marque el paso 2.

**D8 · Herencia de moneda (ticket `pdf-statement-pages-without-currency-pick-no-account`)** → La lógica vive en `PDFPageImport` y la usa la lectura nueva; la hoja de foto general (`ImageSelectionView`) queda sin cablear porque está fuera del `toca:` y crea los borradores página a página. El ticket sigue en backlog con lo hecho y lo que falta.
Por qué: no tocar fuera del `toca:`. Alternativa descartada: moverlo a done sin que la hoja de foto lo use.

**D9 · Sin Pro** → Primera lectura de PDF con `FeatureGateService.enableSetupTrial(for: .imageInput)` y una marca local «ya usó la de regalo»; la segunda abre la oferta Pro de la foto. Excel y CSV, siempre.
Por qué: lo pide el encargo y es el molde de Primeros pasos.

**D10 · «Recuérdamelo mañana»** → Deja el aviso I3 en el Panel vacío en el acto (título «Tu Panel está vacío»; desde el día siguiente, «Te lo recordamos hoy»), y se va con el primer registro. Sin notificación local.
Por qué: pedir permiso de notificaciones en la llegada es otra decisión de producto. Alternativa descartada: programar una notificación.

**D11 · «¿Tienes problemas?»** → Hoja propia con la guía de la web (índice de guías, `IntegracionesGuiasWeb.indice`) y «Escribirle a Yala», con los textos de Integraciones; no hay guía web de importar todavía.
Por qué: no tocar la tabla de Integraciones (no es aditivo necesario).
