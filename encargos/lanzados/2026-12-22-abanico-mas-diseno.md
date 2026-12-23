Yala
# Rediseñar las etiquetas del abanico del «+» con la aprobación de Jürgen
---
card: YAL-710
cierre: cierras-tu
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Views/Shared/BotonMas.swift, YalaTests/AbanicoNombresYFondoYalaIA/, YalaTests/AbanicoMasDiseno/, YalaUITests/AbanicoMasDiseno/, capturas/2026-12-22-abanico-mas-diseno/, docs/propuestas/2026-12-22-abanico-mas-diseno/, tickets/done/abanico-mas-diseno-aprobacion.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día y pidió expresamente que esta sesión **no cierre hasta su aprobación del diseño**.

**MODO MANUAL, pedido explícitamente por Jürgen (22-dic-2026): esta sesión NO cierra sola, NO ejecuta `/cerrar-total` y no hay cierre final sin el GO de Jürgen.** Primero entrega 2 o 3 propuestas en un artifact interactivo vivo de Claude y **quédate abierta esperando a Jürgen en la app de Claude**, para que él te haga comentarios directo ahí mismo y tú iteres en vivo hasta que elija y apruebe cómo va a quedar realmente.

Pedido textual de Jürgen: «Acá en lo del abanico y los nombres, no me gusta cómo ha quedado así el fondo negro, está súper feo. Habría preferido hasta el color de cada botón, y siento que está como muy separado y no me gusta nada. Entonces, ¿encolo una sesión para arreglarlo? Y que esa sesión no cierre hasta que tenga mi aprobación del diseño, que me lo muestre y que yo pueda hacerle comentarios. Últimamente estamos fallando demasiado en diseño y esto implicando muchas sesiones seguidas, así que creo que vamos a tener que poner esta salvaguarda en algunos casos, cuando yo te diga, para que yo tenga el voto final de los diseños que van a salir en las versiones.»

## Contexto

- El PR #1661 «El abanico del «+» dice el nombre de cada opción y Yala IA deja el círculo blanco» (card YAL-694, rama `encargo/2026-12-22-abanico-nombres-y-fondo-yala-ia`) hizo que, al mantener pulsado el «+», cada opción (Manual, Voz, Imagen, Yala IA; en Compartido, Gasto en lugar de Manual) muestre su nombre desde que se abre el abanico. Cada nombre va en una **cápsula negra** (`Capsule().fill(Color.black.opacity(0.85))` en `nombreDelAbanico`, `Yala/App/Views/Shared/BotonMas.swift`): a la izquierda de su círculo y, en la opción de arriba, encima.
- Jürgen vio ese resultado (el «Después» en modo claro) y lo rechazó: el **fondo negro** de las etiquetas se ve muy tosco en modo claro, y las etiquetas se ven **demasiado separadas** de cada botón. Dijo que habría preferido incluso usar **el color de cada botón**, o una solución mucho más integrada y cercana al botón.
- Estado del PR #1661 al escribir este encargo (22-dic, ~12:55 Lima): sigue **OPEN** hacia `2.4`, y **se le desactivó el auto-merge** para que el diseño con fondo negro no entre a `2.4` mientras se rediseña. Su check `tests` estaba en FAILURE y `mergeStateStatus` BLOCKED. La rama del #1661 incluye también los commits del PR #1654 «La mascota flota separada del «+»» (también abierto, con auto-merge). Revisa el estado actual de ambos PRs al empezar: pueden haber cambiado.
- Salvaguarda de diseño: cuando Jürgen lo indica, la sesión de diseño queda abierta para que él tenga el voto final antes de cerrar o mergear. Este encargo es uno de esos casos.

## Qué se pide

### Fase 1 · Propuestas interactivas (antes de tocar código de la app)
Arma **un artifact interactivo vivo de Claude** (design vivo) con **2 o 3 propuestas** para las etiquetas del abanico del «+»:
- Sin el fondo negro tosco. Las propuestas deben verse **integradas y cercanas** a cada botón; al menos una puede explorar usar **el color de cada botón** (fondo, tinte, borde o texto), como sugirió Jürgen. Las otras pueden explorar otras soluciones elegantes (por ejemplo, etiqueta pegada al botón, texto sin cápsula, material translúcido del tema), siempre que resuelvan lo que él criticó.
- **Fiel a los componentes reales de Yala**: toma colores, tamaños, radios, sombras y posiciones de `Yala/App/Views/Shared/BotonMas.swift`, `GotaVivaSobreElMas.swift` y los tokens de `Yala/App/Theme/`. Reproduce el botón «+» expandido con la X, los círculos reales de Manual, Voz, Imagen y Yala IA (incluido el fondo translúcido de Yala IA), y la mascota real si aparece sobre el «+».
- Muestra cada propuesta en **modo claro y modo oscuro**, con el abanico abierto y con una opción resaltada al deslizar, en un marco de iPhone. Incluye cómo se ve en la hoja **«Nuevo registro»** si esa hoja también muestra las opciones con nombre o fondo. Si puedes, muestra también un caso de nombre largo (por ejemplo neerlandés o alemán con letra grande) para ver que no se corta.
- Incluye el diseño actual (el «Después» con cápsulas negras) como punto de comparación.
- Artifact **interactivo**: poder cambiar entre propuestas y entre claro/oscuro, abrir y cerrar el abanico, y resaltar opciones.
- Deja copia del artifact en `docs/propuestas/2026-12-22-abanico-mas-diseno/` (por ejemplo `index.html` y la fuente) y actualízala en cada vuelta.

### Mobbin (regla dura de diseño)
Antes de proponer, consulta **Mobbin** (conector Mobbin) como referencia de patrones elegantes de **menús radiales / speed-dial con etiquetas en iOS** y menús de acción con nombres. Incluye en el artifact unas pocas referencias con su enlace y qué tomaste de cada una. Si Mobbin no está disponible, dilo en la entrega y usa búsqueda web.

### Mientras esperas a Jürgen
- Entrega el enlace al artifact, explica en pocas líneas cada propuesta y pregúntale qué quiere cambiar o cuál prefiere.
- Con cada tanda de comentarios, itera el mismo artifact (o una versión nueva enlazada si hace falta), dile qué cambió y vuelve a esperar. No cierres.
- No implementes en el código de la app ni abras o modifiques PRs de código antes del GO.
- No dejes simuladores booteados ni navegadores de más mientras esperas.

### Fase 2 · Solo después del GO explícito de Jürgen
Cuando Jürgen **apruebe explícitamente** el diseño final en Claude:
1. Implementa la opción aprobada en `Yala/App/Views/Shared/BotonMas.swift` (y sus pruebas), respetando exactamente lo que él aprobó.
2. Decide el camino según el estado del PR #1661:
   - Si el #1661 **sigue abierto**, actualiza ese PR (o abre uno limpio sobre él) con el diseño aprobado, y deja el auto-merge activo solo cuando el diseño aprobado esté dentro.
   - Si el #1661 **ya se mergeó**, parte de `origin/2.4` y abre un PR limpio a `2.4`.
   - Si el #1661 se cerró sin mergear, parte de `origin/2.4` (o de la rama que tenga los nombres, si Jürgen quiere conservarlos) y abre un PR limpio a `2.4`.
   Ten en cuenta la relación con el PR #1654 (la rama del #1661 trae sus commits) para no pisar ni duplicar ese trabajo.
3. Compila y verifica con **capturas reales en simulador** en modo claro y oscuro del abanico abierto (y de «Nuevo registro» si aplica). Permiso explícito: hasta 2 simuladores en la Max, 1 en la Mini, o el iPhone 14 de QA por DeviceMCP. Sigue el pipeline serial de Yala (limpiar, build sin sim booteado, boot 1 sim, pruebas, apagar).
4. Ajusta las pruebas del abanico que dependan del estilo viejo de etiqueta y corre la suite.
5. Deja el PR sin firma de IA en **auto-merge** a `2.4`, con capturas de antes y después.
6. Deja la nota en `tickets/done/abanico-mas-diseno-aprobacion.md`.
7. **Recién entonces** cierra con `/cerrar-total`.

## Qué NO hay que tocar
- No mergees el PR #1661 tal como está ni le vuelvas a activar el auto-merge mientras el diseño tenga el fondo negro rechazado.
- Lo que hace cada opción del abanico, el gesto, el candado de Pro, los colores de los círculos de Manual, Voz e Imagen y la posición de la mascota, salvo que Jürgen lo pida en sus comentarios.
- Otras pantallas, recursos o reglas fuera del abanico.
- No encoles sesiones ni crees cards.

## Reglas de trabajo
- Versión **2.4**: base `origin/2.4`.
- Commits **sin firma de IA**. Español neutro latinoamericano en todo texto visible.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Gate después del CI del PR anterior: si al llegar a la implementación un PR anterior que toca el «+» (#1654 o #1661) sigue en CI, espera a que entre y rebasa una sola vez con el simulador apagado; si su CI falla, no esperes.
- Al cerrar (solo tras el GO): apaga y limpia los sims que usaste; si el PR ya se mergeó, quita el worktree, su DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen. No toques DerivedData de otras sesiones vivas.
- No despliegues nada.

## Cierre
**No cierres por tu cuenta.** No ejecutes `/cerrar-total` ni cierres la sesión hasta que Jürgen dé su **aprobación explícita (GO) del diseño en Claude** y la opción aprobada esté implementada, verificada con capturas y con el PR en auto-merge. Si Jürgen dice que terminó sin aprobar implementación, cierra según lo que él indique.

## Paso 0

- **Estado al empezar (22-dic, 18:57):** el PR de los nombres (#1661) sigue abierto y sin auto-merge; el de la mascota (#1654) sigue abierto, con auto-merge y `tests` en rojo. La base `origin/2.4` no tiene los nombres.
- **Formato:** página interactiva propia, no el lienzo de diseño: hacía falta el gesto real (mantener, deslizar, soltar). https://claude.ai/artifact/NXkM6qbXLXD9yQGbWeBKbS
- **Tres propuestas:** A, etiqueta del color del botón; B, solo texto con el velo del tema; C, ficha como las de cuentas.
- **Asumido:** los cuatro nombres van a la izquierda, también el de Yala IA. Para que quepan, el arco se abre de 168 a 186 pt (192 en C). Se le dice a Jürgen: lo aprueba o lo rechaza con el diseño.
- **Asumido:** en A la etiqueta va un tono más oscura que el círculo, porque el blanco sobre el turquesa no se lee. El color idéntico se puede probar en el artifact.
- **«Nuevo registro»** no cambia: ya pone los nombres sin fondo.
- **Pendiente:** el GO de Jürgen. Hasta entonces, ni código de la app ni PR.
