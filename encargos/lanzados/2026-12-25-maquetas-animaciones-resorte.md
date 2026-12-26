---
card: YAL-29
cierre: cierra-sola
esfuerzo: medium
escrito: 2026-12-25
pruebas-ui: si
toca: tickets/done/maquetas-animaciones-resorte.md
---
# Maquetas: animaciones fluidas de resorte en Yala, como en el video de referencia (propuestas en video para que Jürgen elija)

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: lo que necesite su input va como maquetas con su visto bueno. YAL-29: Jürgen compartió un video de X con animaciones de resorte (https://x.com/salungprastyo/status/2113100863304855896) y quiere algo así en Yala. Ideas anotadas: gasto que al guardar se encoge y cae en Recientes; tarjeta de categoría o presupuesto que se expande a pantalla completa y vuelve; totales que ruedan como odómetro al cambiar semana/mes/año y gráficos que cambian de forma; carga escalonada del Panel con barras llenándose desde cero; píldora y pestañas que se deslizan; hoja de + con rebote. Siguiente paso anotado: una sesión de propuestas con videos cortos; Jürgen elige.

Es una sesión de **maquetas y propuesta**: Jürgen elige antes de que nadie toque el código de producción.

## Qué se pide

1. **Referencias de Mobbin (obligatorio, regla de Jürgen del 17-dic).** Busca en Mobbin cómo resuelven otras apps de finanzas y consumo este mismo problema. Cita de 3 a 6 referencias concretas (app y qué se toma de cada una) en el artifact.
2. **2 o 3 conjuntos concretos de animaciones**, distintos entre sí (por ejemplo: sobrio, medio y expresivo), cada uno con 3 a 5 animaciones de la lista de ideas aplicadas a pantallas reales de Yala. **Graba un video corto del simulador** por conjunto, además de capturas de los momentos clave. Di para cada conjunto qué gana y qué pierde (claridad, tiempo percibido, batería) y cómo se comporta con «Reducir movimiento» activado.
3. **Capturas reales y fieles del simulador**, de la rama actual (`origin/2.4`), para cada propuesta y para el estado de hoy, en iPhone SE y en un iPhone grande, en claro y en oscuro, y con letra grande donde cambie algo. Revisa cada captura antes de entregarla: que sea de esta rama y de esta propuesta, que no tenga textos superpuestos, cortes raros ni pantallas de otra corrida. Para mostrar una propuesta puedes cambiar el código solo en tu árbol de trabajo, sin subirlo. Si alguna propuesta no se puede montar fiel en el simulador, dilo y explica por qué; no la reemplaces por un dibujo que parezca captura.
4. **Artifact visual interactivo en Claude** (nunca solo Markdown ni PDF): las propuestas lado a lado con sus capturas, el estado de hoy como comparación, las referencias de Mobbin, lo que gana y pierde cada una, y tu recomendación. Tiene que servir para que Jürgen elija.
5. Si dejas nota de cierre en `tickets/done/`, usa `tickets/done/maquetas-animaciones-resorte.md`.

## Qué NO hay que tocar

- El código de producción: no subas cambios en pantallas, modelos ni lógica. Los cambios para las capturas se quedan en tu árbol, sin commit.
- No implementes la propuesta elegida: eso va en otra sesión, después de que Jürgen elija.
- Las animaciones actuales de la app.
- `gateway/`, `webapp/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Hay 2 o 3 conjuntos concretos, cada uno con video corto real del simulador y capturas, y el estado de hoy al lado.
- Cada conjunto dice cómo respeta «Reducir movimiento».
- El artifact es visual e interactivo, incluye las referencias de Mobbin y permite elegir.
- El PR, si lo hay, solo trae la nota `tickets/done/maquetas-animaciones-resorte.md` y evidencia; ningún cambio de código de producción. El enlace del artifact queda en la card YAL-29.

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

> Resueltas en autónomo (sesión semi lanzada): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cuánto entra en este PR?** → Solo la propuesta: artifact, evidencia y nota de cierre.
Por qué: Jürgen elige antes de tocar producción. Alternativa descartada: dejar una variante apagada en el código, porque el encargo lo prohíbe.

**D2 · ¿Cuántos conjuntos?** → Tres: A sobrio, B medio, C expresivo.
Por qué: el salto entre ellos se nota en video y permite elegir por intensidad. Alternativa descartada: dos, porque falta el punto medio.

**D3 · ¿Cómo se montan?** → Un solo build con el argumento `-zzAnim A|B|C`; sin él, la app de hoy. Vive en mi árbol, sin commit.
Por qué: mismos datos y mismo binario, así que lo único que cambia es el movimiento. Alternativa descartada: un build por variante, que cuesta tres compilaciones.

**D4 · ¿Con qué datos?** → La semilla `ficha` de la app, en simulador.
Por qué: son datos inventados y creíbles. Alternativa descartada: datos de un iPhone real, prohibidos por el encargo.

**D5 · ¿Qué pasa con «Reducir movimiento»?** → Los tres conjuntos se apagan y queda la app de hoy con ese ajuste.
Por qué: es una salida única y fácil de comprobar. Alternativa descartada: una versión con fundidos por conjunto, que añade tres comportamientos que nadie pidió.

**D6 · ¿Qué iPhone grande?** → iPhone 17 Pro Max, más el iPhone SE (3.ª generación), creados para esto y borrados al final, de uno en uno.
Por qué: en la Mini cabe un simulador encendido. Alternativa descartada: el iPhone 17 Pro que ya existe, que no es el tamaño grande.

**D7 · Mobbin sin sesión iniciada** → Se usan sus páginas públicas y el artifact dice que son pantallas fijas, no animaciones.
Por qué: iniciar sesión pide credenciales de Jürgen. Alternativa descartada: dejar las referencias fuera, porque son obligatorias.
