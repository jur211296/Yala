---
card: YAL-24
cierre: cierra-sola
esfuerzo: medium
escrito: 2026-12-25
pruebas-ui: si
toca: tickets/done/maquetas-hero-de-cada-vista.md
---
# Maquetas: el hero de cada vista, fijo o elegible por la persona (2 o 3 propuestas para que Jürgen elija)

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: lo que necesite su input va como maquetas con su visto bueno. YAL-24: idea de Jürgen del 12-oct: revisar el hero de las vistas y dejar elegir qué muestra (disponible del mes, saldo actual o lo que decida la persona). Personalizable, pero «ver cuál queda definitivo porque puede confundir al usuario». Relacionado con el «≈» del saldo total frente al Disponible y con los heros de Estadísticas y Tendencias. Siguiente paso anotado: propuesta visual con 2-3 opciones para que Jürgen elija, con un default recomendado, si se personaliza o no, dónde se elige y los riesgos de confusión.

Es una sesión de **maquetas y propuesta**: Jürgen elige antes de que nadie toque el código de producción.

## Qué se pide

1. **Referencias de Mobbin (obligatorio, regla de Jürgen del 17-dic).** Busca en Mobbin cómo resuelven otras apps de finanzas y consumo este mismo problema. Cita de 3 a 6 referencias concretas (app y qué se toma de cada una) en el artifact.
2. **2 o 3 propuestas concretas**, por ejemplo: hero fijo con el mejor default; hero que se cambia tocándolo o deslizando; hero elegible desde Ajustes o desde un menú del propio hero. Para cada una, qué muestra el hero del Panel, de Estadísticas y de Tendencias, con componentes reales de Yala. Incluye un default recomendado, dónde se elige si se personaliza, y los riesgos de confusión (sobre todo entre saldo total, disponible del mes y el «≈»). Di qué gana y qué pierde cada una.
3. **Capturas reales y fieles del simulador**, de la rama actual (`origin/2.4`), para cada propuesta y para el estado de hoy, en iPhone SE y en un iPhone grande, en claro y en oscuro, y con letra grande donde cambie algo. Revisa cada captura antes de entregarla: que sea de esta rama y de esta propuesta, que no tenga textos superpuestos, cortes raros ni pantallas de otra corrida. Para mostrar una propuesta puedes cambiar el código solo en tu árbol de trabajo, sin subirlo. Si alguna propuesta no se puede montar fiel en el simulador, dilo y explica por qué; no la reemplaces por un dibujo que parezca captura.
4. **Artifact visual interactivo en Claude** (nunca solo Markdown ni PDF): las propuestas lado a lado con sus capturas, el estado de hoy como comparación, las referencias de Mobbin, lo que gana y pierde cada una, y tu recomendación. Tiene que servir para que Jürgen elija.
5. Si dejas nota de cierre en `tickets/done/`, usa `tickets/done/maquetas-hero-de-cada-vista.md`.

## Qué NO hay que tocar

- El código de producción: no subas cambios en pantallas, modelos ni lógica. Los cambios para las capturas se quedan en tu árbol, sin commit.
- No implementes la propuesta elegida: eso va en otra sesión, después de que Jürgen elija.
- El cálculo de saldos, disponible y el «≈».
- `tickets/backlog/2026-12-02-analisis-flotante-vs-botones-hero.md`: léelo solo si ayuda.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Hay 2 o 3 propuestas concretas del hero, cada una con capturas reales y actuales del simulador en Panel, Estadísticas y Tendencias, y el estado de hoy al lado.
- Cada propuesta dice su default, dónde se elige y sus riesgos de confusión.
- El artifact es visual e interactivo, incluye las referencias de Mobbin y permite elegir.
- El PR, si lo hay, solo trae la nota `tickets/done/maquetas-hero-de-cada-vista.md` y evidencia; ningún cambio de código de producción. El enlace del artifact queda en la card YAL-24.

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

> Resueltas en autónomo (sesión nocturna): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cuánto entra en este PR?** → Solo la propuesta: nota de cierre y encargo con su Paso 0. El artifact y las capturas quedan fuera del repo.
Por qué: Jürgen elige antes de tocar producción. Alternativa descartada: dejar una variante apagada en el código, porque el encargo lo prohíbe.

**D2 · ¿Qué es «el disponible del mes» hoy?** → «Te queda este mes»: ingresos menos gastos del período.
Por qué: «Disponible» se confunde con el saldo del banco o con el límite de la tarjeta, y Yala ya usa «Te queda». Alternativa descartada: revivir «Disponible».

**D3 · ¿Qué propuestas?** → A, la misma cifra fija en las tres vistas; B, tocar la cifra para cambiarla; C, elegirla una vez en el rótulo y que mande en las tres.
Por qué: son los tres comportamientos que pide el encargo y se distinguen al usarlos. Alternativa descartada: fijo con «Te queda» en Estadísticas, porque Jürgen lo retiró el 20-nov por ser una cifra que no salía en ningún otro sitio.

**D4 · ¿Cómo se montan?** → Un solo build con argumentos; sin ellos, la app de hoy. Vive en mi árbol, sin commit, y se guarda como parche en `~/Claude/entregas/`.
Por qué: mismos datos y mismo binario. Alternativa descartada: un build por propuesta.

**D5 · ¿Qué pasa con ingresos o gastos elegidos en Tendencias, y con «Solo gastos»?** → Siguen como hoy en las tres propuestas.
Por qué: ahí la cifra ya sigue a lo que la persona eligió. Alternativa descartada: que el hero elegido mande también ahí.

**D6 · ¿Qué iPhone?** → iPhone 17 Pro Max e iPhone SE (3.ª generación), creados para esto y borrados al final, de uno en uno.
Por qué: en la Mini cabe un simulador encendido. Alternativa descartada: el iPhone 17 Pro que ya existe, que no es el tamaño grande.

**D7 · Mobbin sin sesión iniciada** → Se usan sus páginas públicas y el artifact lo dice.
Por qué: iniciar sesión pide credenciales de Jürgen. Alternativa descartada: dejar las referencias fuera, porque son obligatorias.
