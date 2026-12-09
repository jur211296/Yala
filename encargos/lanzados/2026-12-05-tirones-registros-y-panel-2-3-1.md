Yala
# Encontrar de una vez por qué Yala se traba y calienta el iPhone en toda la app, y arreglar la causa de fondo
---
esfuerzo: high
cierre: cierra-sola
card: tablero-tirones-al-navegar-en-2-3-1-con-miles-de-0a96
toca: Yala/App/Logic/Rendimiento231/, Yala/Seed/DevSeedVolumenRegistros.swift, YalaTests/Rendimiento231/, docs/rendimiento-2-3-1/, tickets/backlog/2026-12-04-tirones-registros-y-panel-2-3-1.md, tickets/done/2026-12-04-tirones-registros-y-panel-2-3-1.md, encargos/lanzados/2026-12-04-tirones-registros-y-panel-2-3-1.md
---

Pedido de Jürgen (4-dic, 22:11, 22:23 y 22:31 Lima, mensajes t2252u, t2256u y t2260u). En su teléfono real (TestFlight 2.3.1, 3078 registros): «No puedo navegar sin tirones. Es grave esto. Creí que era el FAB pero no es.» Y después: «No quiero que quede solo en las páginas que envié, sino que de una vez por todas encontremos el motivo, porque no solo pasa en Panel ni en Registros: también en Estadísticas, en Flujo de caja, en Comparativa… La aplicación tiene que sentirse fluida y tiene que ir a los fotogramas adecuados de un iPhone. Quiero que sea una sesión exhaustiva, o más de una, porque ya tuvimos sesiones de eficiencia y de calentura, y aún así el iPhone se sigue calentando cuando uso Yala, se sigue rompiendo y sigue teniendo tirones.» Aprobó que vaya primera en la cola.

**Esta sesión es la primera de una serie.** Su trabajo es encontrar la causa de fondo en toda la app, medida y no supuesta; arreglar ya lo transversal que sea chico, y dejar listos los encargos de las sesiones de arreglo que hagan falta (Frank los encola, Jürgen ya autorizó más de una sesión). Un solo PR contra `2.3.1` y un solo cierre.

## Contexto
- **Video de Jürgen medido por Frank** (16 s a 60 cuadros por segundo): unos 15 congelamientos de más de 100 ms y el peor de unos 370 ms. De 937 cuadros, solo 639 cambian, o sea unos 40 cuadros por segundo. Se ve sobre todo al desplazarse por Registros, y también en el Panel. Jürgen dice que también pasa en Estadísticas, Flujo de caja y Comparativa. No es el botón flotante.
- **Ya hubo sesiones de rendimiento y no bastaron.** Léelas antes de medir: `tickets/done/2026-11-20-registros-fluidez.md`, `2026-11-20-flujo-de-caja-fluidez.md`, `2026-11-23-estadisticas-fluidez-scroll-y-chips.md`, `2026-11-26-analisis-rendimiento-calentamiento-scroll-iphone14.md`, `2026-11-26-eficiencia-1` a `eficiencia-9` y `groups-tab-missing-panel-perf.md`. Tienes que explicar por qué esos arreglos no se notan en el teléfono de Jürgen: ¿se probaron con poco volumen?, ¿solo en el simulador?, ¿se perdieron en algún merge?, ¿la causa era otra?
- En el tablero hay una card abierta que casi seguro es parte del mismo problema: «Al entrar, el Panel se queda ~20 s en el esqueleto (iPhone 14)» (v2.3.1, high). Inclúyela en la medición, y si la causa es la misma, ciérrala con este PR o mándala a uno de los encargos del punto 7.
- Hoy entró «adoptar la recarga en caliente» (PR 1310, ayudante solo en DEBUG). Confirma que no queda nada de eso activo en Release ni en TestFlight.
- El teléfono personal de Jürgen («iPhone de Jurgen») **no se usa**, porque tiene sus datos reales. Se mide en el iPhone 14 por DeviceMCP, siempre en build **Release**: Debug engaña.
- **REGLA DURA · DATOS REALES SIN RASTRO (Jürgen, 4-dic 23:07 y 23:08 Lima, t2266u y t2267u).** Jürgen dejó el iPhone 14 con **TestFlight 2.3.1 instalado y abierto, con su cuenta REAL de Google** (la misma de su iPhone 18 Pro Max), para que midas con datos reales. **Ningún dato suyo se modifica.** Puedes crear datos de prueba si la medición lo pide, pero **todo lo que crees lo borras antes de cerrar**, sin dejar rastro:
  - Solo creas datos nuevos y propios de la prueba (registros, por ejemplo), cada uno con una nota o descripción que empiece con `PRUEBA-TIRONES`, y llevas la lista de todo lo creado. Al terminar, los borras uno por uno y compruebas que ya no aparecen (ni en la papelera, si la hay). En el cierre va la lista de lo creado y lo borrado.
  - Nunca editas, borras, mueves ni confirmas nada que ya existía: registros, cuentas, Bandeja, pagos, presupuestos, ajustes.
  - Nunca creas nada en **Compartido** ni en grupos (lo verían y notificaría a otras personas), ni algo que mande avisos, correos o mensajes a terceros.
  - Prohibido cerrar sesión, forzar sincronización o restaurar, desinstalar o reinstalar la app de TestFlight, o instalar algo encima.
  - Ante la duda, no toques y anótalo en «Saltado o asumido sin preguntar».
  - Primero mide **ahí**, en la app de TestFlight con los datos reales: es la reproducción fiel del problema. Si Instruments no puede engancharse a la build de TestFlight, mide con la grabación de pantalla (fotogramas y congelamientos), el estado térmico y lo que sí deje medir el sistema. El perfilado fino (Time Profiler, SwiftUI, Hitches, Allocations) hazlo en la build Release de desarrollo con la semilla, que es otra app (Yala Dev) y convive con la de TestFlight.
  - En Yala Dev **no inicies sesión con la cuenta real de Jürgen** ni conectes nada a producción: usa la semilla local.
  - Al terminar, deja la app de TestFlight abierta como estaba.

## Qué se pide
1. **Volumen real.** Si ya existe una semilla con miles de registros, úsala. Si no, crea `Yala/Seed/DevSeedVolumenRegistros.swift` con unos 3100 registros repartidos en unos 18 meses: varias cuentas y monedas, categorías y subcategorías, transferencias, grupos de Compartido, pagos programados, presupuestos, y algunos con foto o nota, como un uso real. Actívala con un argumento de arranque propio y **no toques `DevSeedService.swift`**, porque lo toca otra sesión. Si es imposible enchufarla sin tocarlo, avisa con `BLOQUEANTE:`.
2. **Recorrido completo de la app en el iPhone 14 (Release, con el volumen real)** midiendo con Instruments (Time Profiler, SwiftUI, Animation Hitches, Allocations y Energy/Thermal State):
   - todas las pestañas y sus pantallas principales (Panel, Registros, Estadísticas, Flujo de caja, Comparativa, Presupuestos, Cuentas, Compartido y grupos, Bandeja, Pagos, Ajustes), cambiar de pestaña, abrir y cerrar detalles y hojas, desplazarse y volver atrás;
   - **en reposo:** la app abierta sin tocar nada durante 5 minutos, para ver si gasta CPU, si hay temporizadores, animaciones o `TimelineView` que no paran, sincronización con iCloud o recálculos en bucle. Eso explicaría que se caliente;
   - **en segundo plano y al volver.**
   Por cada pantalla y gesto, anota los cuadros por segundo, los congelamientos de más de 50 ms, la CPU y el estado térmico.
3. **Comparar con la versión publicada.** Mide lo mismo, con el mismo volumen, en la última versión en producción (rama `1.0` o el último tag publicado) y en `2.3.1`, para saber qué empeoró y desde cuándo (usa `git log` y bisección si hace falta).
4. **Encontrar la causa común.** Si el tirón aparece en pantallas tan distintas, lo más probable es algo transversal: el estado global u observable que invalida toda la jerarquía, fetches de SwiftData/Core Data sin límite o en el hilo principal, notificaciones de iCloud que vuelven a cargar todo, formateadores o cálculos por fila, `id` inestables, sombras o efectos de vidrio costosos, imágenes decodificadas en el hilo principal, trabajo pesado en `onAppear` o `task`. Confírmalo con trazas, no con suposiciones.
5. **Arreglar ya lo transversal si es chico y seguro** (por ejemplo, un observable global, un fetch, un temporizador o una animación que no para). La lógica nueva testeable va en `Yala/App/Logic/Rendimiento231/`. Lo que esté fuera de `toca:` lo decides tú si es chico y reversible, y lo anotas en el cierre con el motivo. Si es grande (modelo de datos, sincronización con iCloud, reescribir una pantalla), no lo hagas aquí: va a los encargos del punto 7.
6. **Medir de nuevo** lo que arreglaste, en el iPhone 14 y con el mismo volumen, con el antes y el después. Pruebas en `YalaTests/Rendimiento231/`, incluida una de rendimiento con `measure` sobre la semilla.
7. **Encargos de las siguientes sesiones.** En `docs/rendimiento-2-3-1/`, deja un encargo por sesión de arreglo, listo para encolar, con el formato de los encargos de Yala: proyecto, título, esfuerzo, `cierre: cierra-sola` y un `toca:` acotado a carpetas o archivos concretos. Nunca `Yala/` entero. Que dos sesiones no compartan archivos, para que puedan correr en la Mini y la Max a la vez. Ordénalos por impacto y pon en cada uno la medición que lo justifica y la meta (60 o 120 cuadros por segundo sin congelamientos visibles, y sin calentarse en reposo).
8. Ticket propio en `tickets/` con la card de `card:`, al día.
9. **Un solo PR** contra `2.3.1`, en auto-merge, con un solo rebase sobre `origin/2.3.1` justo antes de empujar. Cierra apenas el PR queda abierto con auto-merge y el CI en marcha. **No esperes el merge** (decisión de Jürgen de hoy, t2255u): lo rojo lo recoge el destrabe de la noche.

## Qué NO hay que tocar
- Solo lo de `toca:`, salvo lo chico y reversible del punto 5. No cambies el modelo de datos ni el esquema de iCloud. No publiques nada.
- No cambies la versión ni subas a TestFlight. No uses el teléfono personal de Jürgen.
- Sin firma de IA. Todo texto en español neutro latinoamericano.

## Cómo se sabe que está bien
- Hay una tabla de toda la app (pantalla y gesto, con cuadros por segundo, congelamientos, CPU y estado térmico) en `2.3.1` y en la versión publicada, con los mismos 3100 registros.
- Están la causa o causas de fondo, con trazas, y la explicación de por qué las sesiones de eficiencia anteriores no bastaron.
- Lo transversal chico está arreglado, con su medición de antes y después.
- En `docs/rendimiento-2-3-1/` quedan los encargos de las siguientes sesiones, con `toca:` separados y ordenados por impacto.
- El PR está abierto en auto-merge contra `2.3.1`.

## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance. Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.

## Cierre
- El informe de cierre va como artifact visual de Claude, no Markdown ni PDF. Lleva la tabla de toda la app, las causas con sus trazas, lo que se arregló con su antes y después, por qué las sesiones anteriores no bastaron y la lista de las siguientes sesiones con su `toca:`. Si grabas video del iPhone 14, guárdalo en el worktree y lista la ruta.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y, si hubo un error del bot, «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, nocturno)

1. **Medición con datos reales sin tocar nada**: Instruments en modo «todos los procesos» (Animation Hitches, Time Profiler, Activity Monitor) contra la build de TestFlight, simbolizada con el dSYM de la build 2.3.1 (1) copiado de la Mini. No se crean datos de prueba en la cuenta real: la navegación basta para reproducir. Lista de creados/borrados: vacía.
2. **Semilla de volumen**: el perfil `rendimiento` existe pero revienta el vigilante de arranque del iPhone real (20 s). Se crea `DevSeedVolumenRegistros` con argumento propio (`-uitest-seed-volumen`) que siembra DESPUÉS del arranque: `rendimiento` + relleno hasta 3.100 en los últimos 18 meses. Enganche: una línea en `AppBootstrapper` (fuera de `toca:`, chico y reversible). `DevSeedService.swift` y `UITestHooks.swift` no se tocan. Fotos: los registros no guardan foto; no aplica.
3. **Perfilado fino**: Yala Dev en `Release-Dev` con `DEBUG` encendido de forma temporal SOLO en el target (como las sesiones de eficiencia); el cambio del `project.pbxproj` no se commitea.
4. **Qué se arregla aquí**: solo lo transversal chico y seguro que las trazas confirmen. Lo grande va a encargos en `docs/rendimiento-2-3-1/` con `toca:` disjuntos.
5. **Comparación con la publicada**: si el tiempo no da para compilar e instalar la 2.3 publicada con el mismo volumen, se compara por código (qué mecanismos de la causa ya existían en 2.3) y se deja la medición A/B en el primer encargo de la serie.
6. **Card del Panel en esqueleto ~20 s**: se mide en la misma tanda; si la causa es la misma, va al encargo correspondiente (no se cierra sin medirla).
