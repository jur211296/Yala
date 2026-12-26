---
card: YAL-27
cierre: cierra-sola
esfuerzo: medium
escrito: 2026-12-25
pruebas-ui: si
toca: tickets/done/maquetas-ciclo-dia-de-pago.md
---
# Maquetas: ciclo del mes según tu día de pago en los selectores de período (2 o 3 propuestas y nombres para que Jürgen elija)

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: lo que necesite su input va como maquetas con su visto bueno. YAL-27: nueva opción en los selectores de período (Panel, presupuestos, Estadísticas, informes): además del mes calendario, un mes que va de día de pago a día de pago (por ejemplo, del 25 al 24), con el día de cobro elegido por la persona. Jürgen aprobó el 19-oct la idea como opción del selector, no como sustituto del mes calendario. El nombre de la opción lo decide Jürgen en la propuesta: «Mes financiero», «De pago a pago» o «Mi mes (desde el día 25)». La competencia (Pablo, usapablo.com) ofrece ciclo personalizado «del 25 al 25». Siguiente paso anotado: propuesta visual del selector con la opción nueva y 2-3 nombres.

Es una sesión de **maquetas y propuesta**: Jürgen elige antes de que nadie toque el código de producción.

## Qué se pide

1. **Referencias de Mobbin (obligatorio, regla de Jürgen del 17-dic).** Busca en Mobbin cómo resuelven otras apps de finanzas y consumo este mismo problema. Cita de 3 a 6 referencias concretas (app y qué se toma de cada una) en el artifact.
2. **2 o 3 propuestas concretas** de cómo entra la opción nueva en el selector de período y dónde se elige el día de pago (por ejemplo en Ajustes o al elegir la opción por primera vez), con componentes reales de Yala. Muestra cómo se lee el rango («25 nov – 24 dic») en el Panel, presupuestos y Estadísticas. Incluye los 2 o 3 nombres candidatos («Mes financiero», «De pago a pago», «Mi mes (desde tu día de pago)») puestos en la pantalla, en español neutro latinoamericano, y di cuál recomiendas y por qué. Di qué gana y qué pierde cada propuesta.
3. **Capturas reales y fieles del simulador**, de la rama actual (`origin/2.4`), para cada propuesta y para el estado de hoy, en iPhone SE y en un iPhone grande, en claro y en oscuro, y con letra grande donde cambie algo. Revisa cada captura antes de entregarla: que sea de esta rama y de esta propuesta, que no tenga textos superpuestos, cortes raros ni pantallas de otra corrida. Para mostrar una propuesta puedes cambiar el código solo en tu árbol de trabajo, sin subirlo. Si alguna propuesta no se puede montar fiel en el simulador, dilo y explica por qué; no la reemplaces por un dibujo que parezca captura.
4. **Artifact visual interactivo en Claude** (nunca solo Markdown ni PDF): las propuestas lado a lado con sus capturas, el estado de hoy como comparación, las referencias de Mobbin, lo que gana y pierde cada una, y tu recomendación. Tiene que servir para que Jürgen elija.
5. Si dejas nota de cierre en `tickets/done/`, usa `tickets/done/maquetas-ciclo-dia-de-pago.md`.

## Qué NO hay que tocar

- El código de producción: no subas cambios en pantallas, modelos ni lógica. Los cambios para las capturas se quedan en tu árbol, sin commit.
- No implementes la propuesta elegida: eso va en otra sesión, después de que Jürgen elija.
- El cálculo actual por mes calendario y los períodos existentes.
- `DetailPeriod` (`Yala/App/Models/SharedModels.swift`) y `WidgetPeriod`: solo como referencia.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Hay 2 o 3 propuestas concretas del selector con la opción nueva y dónde se elige el día de pago, cada una con capturas reales y actuales del simulador, y el estado de hoy al lado.
- Los nombres candidatos se ven puestos en pantalla, con una recomendación.
- El artifact es visual e interactivo, incluye las referencias de Mobbin y permite elegir.
- El PR, si lo hay, solo trae la nota `tickets/done/maquetas-ciclo-dia-de-pago.md` y evidencia; ningún cambio de código de producción. El enlace del artifact queda en la card YAL-27.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que cada punto sigue vigente; si alguno ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros. El catálogo de textos (`Yala/Resources`) no se reserva: textos nuevos en su bloque, en los 16 idiomas.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas sin consultar: menores y reversibles. Lo que elige Jürgen va en el artifact.

**D1 · ¿Cuántas propuestas y en qué se diferencian?** → Tres, por el sitio donde vive el día de pago: A, la primera vez que eliges la opción; B, en Ajustes; C, dentro de una hoja de período.
Por qué: es la decisión que cambia el trabajo y quién descubre la función. Descartado: tres estilos del mismo menú.

**D2 · ¿Con qué día se dibuja?** → Día 28 (28 nov – 27 dic). Hoy es 25-dic: con el 25 el ciclo empezaría hoy y saldría vacío.

**D3 · ¿Con qué datos?** → La semilla «realista», con el sueldo movido del día 1 al 28 en todas las capturas, también las de hoy.

**D4 · ¿Cómo se monta?** → Sobre el rango personalizado que ya existe, así las cifras las calcula la app. Nada de esto se commitea.

**D5 · ¿Dónde se captura?** → iPhone 17 Pro Max y SE, claro y oscuro, y letra grande en el SE. Uno a la vez en la Mini.

**D6 · Nombre recomendado** → «Mi mes». Corto, cabe en la píldora y su anterior sale natural; las fechas van siempre al lado para que no se confunda con «Este mes».
