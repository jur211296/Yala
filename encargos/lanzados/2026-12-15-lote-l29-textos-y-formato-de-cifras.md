Yala
# Lote L29 · Textos y formato de cifras: miles desde 4 cifras en Perú, voseo parejo en Argentina y pulido de textos
---
toca: Yala/Utils/CurrencyFormattingHelper.swift, Yala/Seed/DevSeedDrafts.swift, Yala/App/Views/Reports/CashFlow/CrearPlan/, Yala/Resources/es-AR.lproj/, YalaTests/LoteL29Textos/, tickets/backlog/2026-12-15-lote-l29-textos-y-formato-de-cifras.md, tickets/done/2026-12-15-lote-l29-textos-y-formato-de-cifras.md
cierre: cierra-sola
esfuerzo: high
card: YAL-117
escrito: 2026-12-15
pruebas-ui: no
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es el lote L29 del roadmap de 2.4 (puesto 43). card YAL-117, https://linear.app/yala-pe/issue/YAL-117. Unas 1-2 h.

## Contexto
Cinco cards: YAL-104 (con idioma español y región Perú, la app enseña 4 cifras sin separador de miles y los campos sí lo ponen; ya decidido: miles desde 4 cifras), YAL-68 (en español de Argentina, «Dónde viven tus datos» y otros avisos salen en tuteo y el resto de la app en voseo), YAL-106 (pulido chico: Yala IA «no está disponible» tras el consentimiento, paso 6 del chequeo y fecha en minúscula bajo la gráfica en inglés), YAL-105 (el comentario de los gastos de ejemplo de la Bandeja dice «notas fijas, no localizadas» cuando ya salen en el idioma de la app) y YAL-93 («Crear mi plan» propuso distinto con los mismos datos: Hogar › Otros salió en tres corridas y faltó en una). Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-104, YAL-68, YAL-106, YAL-105, YAL-93), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

Revisado el 15-dic: ninguna está hecha.

## Qué se pide
1. YAL-104: el formato de cifras pone separador de miles desde 4 cifras en es-PE igual que los campos, en un solo sitio (`CurrencyFormattingHelper`), sin romper otras regiones.
2. YAL-68: todo es-AR en voseo; recorre las tablas de `Yala/Resources/es-AR.lproj/` buscando tuteo.
3. YAL-106 y YAL-105: los arreglos chicos que piden; si un texto vive en otra tabla de idioma, cambio puntual y anotado.
4. YAL-93: «Crear mi plan» propone lo mismo con los mismos datos (determinista). Encuentra la causa (orden, umbral o azar) y fíjala.
5. Pruebas nuevas en `YalaTests/LoteL29Textos/`: formato en es-PE, es-419, en-US y pt-BR con 999, 1000, 12480.5; ningún tuteo en es-AR; «Crear mi plan» igual en 5 corridas.

## Cómo se sabe que está bien
- Pruebas nuevas en verde y la suite completa una vez antes del PR.
- Capturas de antes y después de las cifras en es-PE y de dos avisos en es-AR.
- Cada card cerrada con `Part of` en el PR.

## Qué NO hay que tocar
- `Localizable.strings` de los demás idiomas: solo lo que pidan estas cards. Otras sesiones pueden estar tocando esas tablas: haz el rebase al final y resuelve solo tus líneas.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador; no reintentes en bucle.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de las cifras y los textos, y la causa del plan distinto explicada en simple. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-l29-textos-y-formato-de-cifras.md` (card YAL-117, https://linear.app/yala-pe/issue/YAL-117); al cerrar, pásalo a `tickets/done/2026-12-15-lote-l29-textos-y-formato-de-cifras.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
- En el cuerpo del PR, `Part of` con cada card que cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → cabe en un PR: 5 cards chicas; el voseo toca muchas líneas de tablas pero es una sola pieza.
Por qué: no hay pieza que pueda quedar a medias sin dejar incoherencia. Alternativa descartada: partir el voseo en otro encargo (deja es-AR mitad y mitad otra semana).

**D1 · YAL-105 (comentario de los gastos de ejemplo)** → no se toca: ya está hecho en `origin/2.4` (PR «Retoques de la Bandeja», #1482); `DevSeedDrafts.swift` ya dice «Notas localizadas». Se cierra la card con esa evidencia.

**D2 · YAL-104 · dónde agrupar desde 4 cifras** → `minimumGroupingDigits = 1` en los formateadores cacheados de `CurrencyFormattingHelper`, para todos los idiomas.
Por qué: la decisión de Jürgen (1-dic) es «miles desde 4 cifras en toda la app, igual que los campos», y los campos agrupan así en todos los idiomas; medido con `NumberFormatter`: es-PE, es-419, en-US, pt-BR y es-AR ya agrupaban desde 4 y no cambian; cambian el español de España con región Perú (`es_ES@rg=pezzzz`, «1000.00» → «1,000.00», que es lo que vio Jürgen) y es-ES. Alternativa descartada: solo es-PE (deja es-ES y pl con la misma incoherencia campo/cifra). Los demás `NumberFormatter` sueltos de la app (≈40) quedan fuera: se anotan en «Encontrado».

**D3 · YAL-68 · alcance del voseo** → todas las tablas `es-AR.lproj` (`.strings` y `.stringsdict`): presente de tú → vos, «tú/ti/contigo» → «vos/con vos», imperativos (con pronombre pegado y sueltos) → voseo. Se quedan como están: subjuntivos («cuando quieras») y negativos («no te preocupes»), que es la norma escrita rioplatense; y las frases que Siri entrena (`siriShortcuts.siri.*`, `siriShortcuts.phrase.*`, «Anota un gasto en Yala» citado), porque Siri reconoce el texto exacto del catálogo en español.
Por qué: BRAND-VOICE §9.4 pide voseo verbal; cambiar una frase de Siri rompería la coincidencia con lo que Siri entrena. Alternativa descartada: pasar también los negativos a «no te preocupés» (registro más coloquial, BRAND-VOICE no lo pide).

**D4 · YAL-68 · cómo distinguir orden de descripción** → la misma clave en inglés decide («Read…» es orden, «Reads…» es descripción); lo que el inglés no aclara, revisado a mano.
Por qué: en tuteo, el imperativo y la tercera persona se escriben igual («Lee tus cuentas»). Alternativa descartada: convertir toda palabra a principio de frase (cambiaba «Cuenta» sustantivo por «Contá»).

**D5 · YAL-106 · fecha en minúscula en inglés** → `PanelTrendSummaryLogic.shortDate` pasa por `SmartAxisHelper.chartDateCased` (mayúscula en inglés, minúscula en los demás), la misma regla del eje.
Por qué: una sola regla para eje, globo y línea bajo la gráfica. Ampliación puntual fuera del `toca:`.

**D6 · YAL-106 · paso 6 del gate** → `.claude/commands/gate.md` pasa `--rojos-interfaz <N>` en el ejemplo de sellar y explica cuándo; su caso entra en `qa/scripts/verificado-en-commit-test.sh`.
Por qué: era lo pendiente que dejó el pulido del 1-dic. Ampliación puntual fuera del `toca:`.

**D7 · YAL-106 · Yala IA «no está disponible» tras el consentimiento** → las sugerencias del día se reintentan dos veces (1,5 s y 3 s) antes de marcar el chat como no disponible, solo con red.
Por qué: el chat entero cae a «no disponible» si falla la PRIMERA petición de sugerencias, y «Reintentar» lo arregló al instante (caso único en el iPhone 14). Causa inferida, no medida: la primera petición de una instalación (token de sesión del gateway). Alternativa descartada: no tocar nada por ser un caso único (Jürgen pidió los tres puntos corregidos o descartados con motivo; un reintento corto es barato y reversible). Ampliación puntual fuera del `toca:` (`ChatAssistantViewModel`, `ChatAvailabilityLogic`).

**D8 · YAL-93 · causa de «Crear mi plan» distinto** → la causa está en la SEMILLA, no en la propuesta: `DevSeedService.buildSubcategoryLookup` arma un mapa por nombre y hay dos «Otros» (Compras y Hogar) y dos «Transferencia entre cuentas»; la lectura no tiene orden, así que las compras «Otros» caían unas veces en Hogar › Otros y otras en Compras › Otros. Se fija con un desempate estable: gana la de la categoría que va antes y, dentro, la subcategoría que va antes (las compras «Otros» quedan siempre en Compras › Otros, que es lo que la semilla quiere decir). Medido: la card cuenta que en la corrida distinta el dinero de «Otros» acababa en el «otros» del plan, que es lo que pasa cuando cae en Compras › Otros sin meses suficientes para salir elegida. Inferido, no reproducido: por qué la primera instalación lee en otro orden. Además, la propuesta ordena por monto sin desempate y parte de un diccionario: con montos iguales el orden de las líneas podía cambiar; se desempata por nombre.
Por qué: el encargo pide la propuesta determinista con los mismos datos y una prueba de 5 corridas. Alternativa descartada: solo anotarlo y descartar la card (el encargo, que gana sobre la card, pide fijarlo). Ampliaciones puntuales fuera del `toca:` (`DevSeedService.swift`, `CashFlowPlanViewModel.swift`).

**D9 · Pruebas** → `YalaTests/LoteL29Textos/`: formato en es-PE, es-419, en-US y pt-BR con 999, 1000 y 12480.5; un escáner de tuteo sobre las tablas es-AR (formas inequívocas); la propuesta igual en 5 corridas; el mapa de la semilla estable con la lectura barajada; la fecha corta en inglés; los reintentos de sugerencias.
