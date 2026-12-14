Yala
# Live Activity de Apple Pay y sus hermanas: la tarjeta índigo con el logo de Yala en la pantalla bloqueada y la isla (pieza 2 de 2)
card: YAL-421
toca: YalaWidgets/Assets.xcassets/YalaLogo.imageset/, YalaWidgets/Assets.xcassets/YalaIconBranded.imageset/, YalaWidgets/Theme/WidgetColors.swift, YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift, YalaTests/WidgetDesignSystemParityTests.swift, YalaTests/LiveActivities24/IdentidadTarjeta/, tickets/backlog/2026-12-12-live-activity-identidad-yala.md, tickets/done/2026-12-13-live-activity-identidad-tarjeta-construida.md, capturas/2026-12-13-live-activity-identidad-tarjeta/
cierre: cierra-sola
esfuerzo: high

## Contexto
Maquetas de la Live Activity de Apple Pay con identidad de Yala (YAL-407, PR #1458, ya mergeado). Jürgen eligió todo lo recomendado. Esta pieza es **la cara**: el fondo índigo, el logo y el icono de Yala en las cuatro tarjetas y la isla. Los textos nuevos de botones y etiquetas y el monto corto de la isla son la pieza 1 (card YAL-420, otra sesión en paralelo, no la hagas).

## Lo que decidió Jürgen (13-dic, 16:11 Lima): «todo los recomendados»
Son las seis decisiones de las maquetas (`docs/propuestas/live-activity-identidad-yala/index.html`, artifact https://claude.ai/artifact/FEx5Te5D7C9n34Cy14yqnU), todas con su recomendada:
1. Cara de la tarjeta: **B «Tarjeta índigo»**.
2. El mismo diseño para las **cuatro** tarjetas (Apple Pay, pago planificado, presupuesto, voz).
3. Monto en la isla: **sin «S/» y sin decimales desde 1 000**.
4. Botón cuando falta la cuenta o la categoría: **«Aprobar en Yala»** (hoy «Completar»).
5. Botón cuando falta el monto: **«Poner el monto en Yala»** (hoy «Completar en Yala»).
6. Etiquetas de lo que falta: **«Falta la cuenta»** y **«Falta la categoría»** (hoy «Sin cuenta» / «Sin categoría»).
El ticket `tickets/backlog/2026-12-12-live-activity-identidad-yala.md` (léelo entero) tiene el detalle y los riesgos. Es una de dos piezas encadenadas: la 1 son los textos y el monto corto (decisiones 3 a 6); la 2 es la cara índigo con el logo (decisiones 1 y 2). Se encolan juntas y no se esperan entre sí.

## Qué se pide
1. **Recursos.** En `YalaWidgets/Assets.xcassets/` dos imagesets nuevos que son copias de los de la app (`Yala/Resources/Assets.xcassets/YalaLogo.imageset` y `YalaIconBranded.imageset`): `YalaLogo` (SVG vectorial con `preserves-vector-representation`) y `YalaIconBranded` (@2x/@3x). No edites los de la app.
2. **Colores.** En `WidgetColors.swift` dos colores de fondo de la tarjeta viva: claro degradado `#7275F3→#4E47E0`, oscuro `#3A35A8→#211D6B`, con su prueba de contraste en `WidgetDesignSystemParityTests` (texto blanco ≥ 4,5:1 en el punto más claro).
3. **Pantalla bloqueada.** En `LiveActivities24Tarjetas.swift`: `TarjetaVivaPantalla` con el fondo índigo, fila superior con el logo «yala» a la izquierda y el monto grande a la derecha, y título + detalle en una línea; `TarjetaVivaBotonVista` con el botón principal blanco y texto índigo; `TarjetaVivaPildoras` en ámbar sólido sobre índigo. Igual en las cuatro tarjetas (Apple Pay, pago planificado, presupuesto, voz).
4. **Isla.** `TarjetaVivaIsla`: logo escrito a la izquierda en la compacta, icono de Yala en la mínima y, en la expandida, el logo con el monto entero; `keylineTint` con el índigo. El `.frame(maxWidth: 64)` del lado derecho se quita **solo si** el texto corto de la pieza 1 ya está en `origin/2.4` al rebasar (míralo con `git log`); si no está, déjalo y anótalo en el cierre. No edites los textos ni la regla del monto: son de la pieza 1.
5. **Alto.** Mide que la tarjeta no pase de **160 pt** en claro, oscuro y AX5 (la cabecera ya se perdió una vez por eso). Si con AX5 el título + detalle en una línea no basta, cae a la variante A «Sello Yala» en tamaños de accesibilidad y anótalo en «Decidido sin consultar».
6. Cierra el ticket de backlog: borra `tickets/backlog/2026-12-12-live-activity-identidad-yala.md` (convención del repo) y escribe la nota en `tickets/done/2026-12-13-live-activity-identidad-tarjeta-construida.md`, que enlaza YAL-421, YAL-420 y YAL-407 y dice qué quedó de la pieza 1.

## Qué NO hay que tocar
Los textos de `LiveActivities24.strings`, `LiveActivities24Logica.swift`, `LiveActivities24ApplePay.swift`, `LiveActivities24Pago.swift`, `LiveActivities24Presupuesto.swift` (pieza 1); la lógica de cuenta, categoría y cierre; los imagesets de la app; gateway y servidor. No inventes diseño: es exactamente la propuesta B de las maquetas.

## Riesgos conocidos
- El SVG del logo tiene las letras en blanco fijo: sirve sobre índigo, no sobre fondo claro.
- Las piezas anteriores (cuenta/categoría y cierre, ya mergeadas) cambiaron estados y botones de `LiveActivities24Tarjetas.swift`: léelo tal como está en `origin/2.4`, no como en el ticket.
- Si la pieza 1 entra mientras trabajas y rebasas con conflicto en `LiveActivities24Tarjetas.swift`, conserva lo suyo (no toca ese archivo, así que no debería) y vuelve a poner solo tu cambio.

## Pruebas
- Unit en `YalaTests/LiveActivities24/IdentidadTarjeta/` (por ejemplo, que los dos imagesets existen en el widget y que los colores de fondo cumplen el contraste) y el test de contraste en `WidgetDesignSystemParityTests`.
- Mutante: baja el contraste de un color (aclara el punto más claro), confirma que el test falla y déjalo en la nota de cierre.
- Capturas en simulador con `-uitest-live-demo` (applepay, applepay-sin-cuenta, applepay-sin-monto, applepay-guardado, pago, presupuesto-90, voz) en claro, oscuro y AX5, antes y después, midiendo el alto. Ojo: el simulador no pinta la isla en sus capturas; para verla usa el iPhone 14 por DeviceMCP con el gancho (sin pago real) o dilo en el cierre. «Antes» ya hay en `docs/propuestas/live-activity-identidad-yala/`; repítelas si cambió la pantalla.

## Cómo se sabe que está bien
- [ ] Las cuatro tarjetas se ven índigo con el logo de Yala en claro, oscuro y AX5, sin pasar de 160 pt.
- [ ] La isla compacta, mínima y expandida muestra logo e icono de Yala y el monto no se corta.
- [ ] El texto blanco cumple 4,5:1; la prueba y su mutante lo demuestran.
- [ ] Guardar, Editar, Deshacer y los demás botones siguen funcionando; con las Live Activities apagadas todo sigue como hoy.
- [ ] PR en auto-merge con «Part of YAL-407» y «YAL-421».

## Seguridad
Pruebas solo en simulador con Yala Dev (`test@yala-app.pe`) o, si hace falta algo real, el iPhone 14 con las reglas de abajo. El esquema de iCloud solo va a Development. Sin pagos reales. No toques datos reales de Jürgen.

## Reglas
- Base `origin/2.4` (worktree propio, PR contra `2.4`). Compila UNA vez con `xcodebuild build-for-testing` (simulador por su id, `-derivedDataPath` propio, `-jobs 2` en la Mini sin simulador encendido) y corre solo los tests filtrados de lo tuyo con `test-without-building -only-testing:…`, sin recompilar; la suite completa, una sola vez al final. Los tests nuevos van en su propia subcarpeta.
- Pipeline serial: limpiar, build sin simulador booteado, bootear 1 simulador, tests y capturas, apagar.
- Permiso para un segundo simulador (tope: 2 en la Max y 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Pruebas solo en Yala Dev con `test@yala-app.pe`; no pidas ni busques su contraseña.
- **iPhone 14 (si lo usas):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos que ya existan. Todo dato de prueba se llama `PRUEBA-…` y se borra antes de cerrar (lístalo en el cierre). Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, restaures, desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. **Ningún pago real** con Apple Pay: abre la tarjeta con los ganchos de prueba (`-uitest-live-demo`, `LiveActivities24PruebaUI`). Si sale «el iPhone 14 está ocupado», sigue con el simulador y no reintentes en bucle. El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales. Si algo vital te bloquea, déjalo como checkpoint o `BLOQUEANTE:`; no lo saltes.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. No toques nada fuera de la lista ni los archivos de otras sesiones. No toques los `.strings` ni los archivos de lógica de la pieza 1 (sesión paralela).
- **Ningún despliegue** (gateway, Supabase, Worker, CloudKit, push): lo hace Dan. Esto no necesita servidor ni esquema.
- No esperes a ningún otro PR ni a su CI. Rebasa **una sola vez** sobre `origin/2.4` antes de abrir el PR (con el simulador apagado), déjalo en auto-merge y cierra **sin esperar el CI ni otros PR**.
- Commits y PR **sin firma de IA** (ni «Co-Authored-By», ni «Generated with»). Un solo PR, con «Part of YAL-407» y la card de esta pieza en el cuerpo.
- Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga y borra los simuladores que abriste.
- Objetivo ~2 h y ~15 archivos de código. Si pasas de 5 compactaciones, cierra con PR parcial (solo lo estable) y deja el encargo de continuación escrito en «lista para lanzar».
- Cada ticket nuevo que descubras crea o enlaza su card (`tablero crear … --agente frank --relacionada-con YAL-407`) y la anotas en el cierre.
- Entregable visual: **artifact de Claude** con capturas antes y después (en lenguaje de usuario, con el link al PR), guardadas también en `capturas/2026-12-13-live-activity-identidad-tarjeta/`. Nunca Markdown ni PDF como entregable para Jürgen.
- El cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección» (cada una con su motivo o «Nada»).
- Termina con `/cerrar-total`.

## Cierre
Ticket de backlog borrado y nota en `tickets/done/` con los nombres de `toca:`. Artifact visual con el antes y el después de las cuatro tarjetas. Card YAL-421 a «in qa» a nombre de Jürgen: él debe mirar la tarjeta en su iPhone (con un pago de prueba por el gancho, sin Apple Pay real); si no queda nada que mirar, a done (lo hace /cerrar-total).

## Paso 0

Ficheros (nota, no pregunta): dos imagesets copiados en `YalaWidgets/Assets.xcassets/`, dos colores en
`WidgetColors.swift` (+ el relleno de pastillas y botones secundarios), `LiveActivities24Tarjetas.swift`,
`WidgetDesignSystemParityTests.swift`, tests nuevos en `YalaTests/LiveActivities24/IdentidadTarjeta/`, ticket de
backlog borrado y nota en `tickets/done/`, capturas.

Decisiones (medidas, no inferidas):

1. **El punto claro del degradado no puede ser #7275F3.** Medido con WCAG: blanco sobre #7275F3 da 3,78:1, y el
   encargo exige ≥ 4,5:1 en el punto más claro. → Claro `#6063F1 → #4E47E0` (#6063F1 es el índigo de marca,
   `WidgetColors.primary`: 4,61:1). Oscuro sin cambio (`#3A35A8 → #211D6B`, 9,31:1). Es la menor desviación que cumple
   el criterio; se anota en «Decidido sin consultar».
2. **El texto secundario va en blanco entero, no al 80 %** como en la maqueta: al 80 % sobre #6063F1 da 3,56:1. La
   jerarquía la da el peso (título en negrita, detalle normal).
3. **Pastillas sin tono y botones secundarios**: en la maqueta, blanco al 20 % con texto blanco = 3,27:1 en claro. →
   relleno adaptativo: en oscuro el de la maqueta (blanco 20 %, 5,56:1); en claro negro al 18 % (6,32:1).
4. Pastilla de «saber» (falta algo): ámbar sólido `#FFC46B` con texto `#3A2400` (9,33:1), la de la maqueta.
5. El SVG del logo trae margen a los lados (el glifo ocupa un tercio del ancho, centrado; medido con magick): se
   recorta en la vista, sin editar el SVG copiado (copia byte a byte de la app).
6. La isla mínima enseña siempre el icono de Yala (también al terminar), como dice el encargo.
7. Isla expandida como la maqueta B: logo a la izquierda, monto entero a la derecha y, debajo, título en negrita,
   detalle en una línea, pastillas y botones (principal blanco con texto índigo, secundarios `#26262E`).
8. El `.frame(maxWidth: 64)` se decide al rebasar mirando si la pieza 1 está en `origin/2.4`.
