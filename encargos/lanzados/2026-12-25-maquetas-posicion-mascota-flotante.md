---
card: YAL-771
cierre: cierra-sola
esfuerzo: medium
escrito: 2026-12-25
pruebas-ui: si
toca: Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/Views/Shared/BotonMas.swift, Yala/App/Theme/DesignTokens.swift, tickets/done/maquetas-posicion-mascota-flotante.md
---
# Maquetas: dónde va la mascota que flota encima del «+» (2 o 3 posiciones con capturas, para que Jürgen elija)

## Contexto

Escrito: 2026-12-25. Jürgen contestó el recordatorio de las 10:00 del 25-dic (t2573u): «Encola lo que recomiendas.» Una de las dos recomendaciones era esta: preparar dos o tres posiciones para la mascota flotante, con capturas, para que él elija.

Card YAL-771, nacida del barrido de 2.4 del 24-dic (YAL-765, nota `tickets/done/barrido-2-4-tras-los-tres-lotes.md`, hallazgo H1). Con la pantalla tal como abre, la mascota que flota encima del «+» (`GotaVivaSobreElMas`, dentro de `BotonMas`; el sitio reservado al final de cada página está en `DesignTokens.compactFabClearance`) queda sobre contenido:

- Panel, iPhone SE, cuando sale la tarjeta «Pérdida por tipo de cambio»: tapa el número de Salud financiera.
- Registros, iPhone SE: tapa el importe de una fila y el total del día.
- Compartido, iPhone SE con letra grande: tapa el final del texto de la otra mascota.
- Compartido, iPhone 17 Pro Max con letra grande en portugués: pisa el botón «Ver grupos».

Al desplazar la página se ve todo: el sitio que se dejó al final de cada página (#1654) funciona. Viene de #1654 (card YAL-678, en QA): está en las builds 7, 8 y 9 de 2.4, y no en la 2.3.1 publicada. El pedido original de Jürgen decía «ni tapar montos», así que conviene mirarlo junto con el visto bueno de YAL-678.

Capturas del barrido, en la Max: `~/Claude/entregas/2026-12-24-barrido-2-4-tras-los-tres-lotes/evidencia/` (se-01-panel, se-30-registros-en-oscuro, se-21-grupos-pt, pm-01-grupos-pt-BR-claro). Úsalas solo como referencia del problema: las capturas que entregues tienen que ser nuevas, de esta rama.

Es una sesión de **maquetas y propuesta**: Jürgen elige antes de que nadie toque el código de producción.

## Qué se pide

1. **Referencias de Mobbin (obligatorio, regla de Jürgen del 17-dic).** Busca en Mobbin cómo resuelven otras apps de finanzas y consumo los botones flotantes con un elemento encima o al lado (posición, tamaño, separación, comportamiento al desplazar). Cita de 3 a 6 referencias concretas (app y qué se toma de cada una) en el artifact.
2. **2 o 3 posiciones concretas**, distintas entre sí y realizables. Por ejemplo: la mascota al lado del «+» en vez de encima; más arriba o más pegada al borde; que se aparte o se haga chica mientras se desplaza y vuelva al parar; o dejarla donde está y apartar el contenido de otra forma. Elige tú las que mejor resuelvan los cuatro casos, y di para cada una qué gana y qué pierde (incluido si el «+» se sigue tocando entero y si la mascota sigue abriendo Yala IA de un toque).
3. **Capturas reales y fieles del simulador**, de la rama actual (`origin/2.4`), para cada posición y para el estado de hoy:
   - iPhone SE, letra normal y letra grande (XXL), en claro y en oscuro donde cambie algo.
   - Pantallas: Panel (con la tarjeta «Pérdida por tipo de cambio» si se puede montar con las semillas), Registros y Compartido. Suma el iPhone 17 Pro Max con letra grande en portugués para Compartido, que es donde pisaba «Ver grupos».
   - Pantalla tal como abre, sin desplazar, que es donde aparece el problema.
   - Revisa cada captura antes de entregarla: que sea de esta rama y de esta posición, que no tenga textos superpuestos, cortes raros ni pantallas de otra corrida, y que se vea si la mascota tapa un importe o un botón.
   - Para mostrar una posición puedes cambiar el código solo en tu árbol de trabajo, sin subirlo. Si alguna posición no se puede montar fiel en el simulador, dilo y explica por qué; no la reemplaces por un dibujo que parezca captura.
4. **Artifact visual interactivo en Claude** (nunca solo Markdown ni PDF): las posiciones lado a lado con sus capturas, el estado de hoy como comparación, las referencias de Mobbin, lo que gana y pierde cada una, y tu recomendación. Tiene que servir para que Jürgen elija una posición.
5. Si dejas nota de cierre en `tickets/done/`, usa un nombre distinto al del ticket, con prefijo `maquetas-`: `tickets/done/maquetas-posicion-mascota-flotante.md`.

## Qué NO hay que tocar

- El código de producción: no subas cambios en `GotaVivaSobreElMas.swift`, `BotonMas.swift`, `DesignTokens.swift` ni en ninguna pantalla. Los cambios de posición se quedan en tu árbol, sin commit.
- No implementes la posición elegida: eso va en otra sesión, después de que Jürgen elija.
- Lo del lote de cinco detalles chicos (pagos planificados, conciliación, prueba del SE, gate local, regla del CI), que corre en paralelo.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Hay 2 o 3 posiciones concretas, cada una con capturas reales y actuales del simulador en iPhone SE (letra normal y grande) en Panel, Registros y Compartido, más Compartido en Pro Max con letra grande en portugués, y el estado de hoy al lado.
- Ninguna captura tiene textos superpuestos ni es vieja.
- El artifact es visual e interactivo, incluye las referencias de Mobbin y permite elegir.
- El PR, si lo hay, solo trae la nota `tickets/done/maquetas-posicion-mascota-flotante.md` y evidencia; ningún cambio de código de producción. El enlace del artifact queda en la card YAL-771.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que el problema sigue vigente; si ya está resuelto, no sigas y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) si necesitas compilar.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
