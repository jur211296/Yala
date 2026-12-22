Yala
# Poner nombres en el abanico del «+» y quitar el fondo blanco de Yala IA

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-694
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Views/Shared/BotonMas.swift, Yala/App/Views/Shared/FABStackView.swift, Yala/App/Theme/DesignTokens.swift, YalaTests/AbanicoNombresYFondoYalaIA/, YalaUITests/AbanicoNombresYFondoYalaIA/, tickets/done/abanico-nombres-y-fondo-yala-ia.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Encola el pedido de nombres en el abanico»).

## Contexto

Pedido de Jürgen del 22-dic al revisar en QA el lote 2 de la build 7 (decisión registrada desde la card del lote 2). Al mantener pulsado el «+» sale un abanico de cuatro círculos sin nombre, y hay que adivinar cuál es cuál. Además, en modo claro el fondo blanco detrás de la mascota en la opción Yala IA resalta demasiado; sugiere algo transparente.

El encargo está escrito en la card «Poner nombres en el abanico del «+» y quitar el fondo blanco de Yala IA»: léela con `tablero ver YAL-694`.

El PR #1654 («La mascota flota separada del «+» y lo de Yala IA queda en orden») cambió estos mismos botones (`Yala/App/Views/Shared/BotonMas.swift`). Arranca sobre la base `2.4` que haya. Si necesitas ver el código de ese PR, léelo con `git fetch origin pull/1654/head` y `git show`. Sin esperar el CI ni el merge de otro PR, justo antes de abrir tu PR, rebasa una sola vez sobre `origin/2.4` y resuelve tú los choques, conservando lo que hizo ese PR.

## Qué se pide

1. En el abanico del «+» (mantener pulsado), cada botón muestra su nombre desde que se abre: Manual, Voz, Imagen y Yala IA. Hoy el nombre solo sale en el que tienes resaltado con el dedo. Que se lean sobre cualquier fondo, sin taparse entre sí ni con la mascota, la X o la barra de abajo, y sin salirse de la pantalla.
2. Quitar el círculo blanco sólido detrás de la mascota en la opción Yala IA en modo claro, en el abanico y en la hoja «Nuevo registro». Prueba primero un fondo transparente o translúcido, compara 2 o 3 acabados en capturas y deja el que mejor se integre con los otros botones. No vuelve el amarillo.
3. Antes de diseñar, usa **Mobbin** como referencia (abanicos, menús radiales y botones con etiqueta de apps de finanzas y similares). Si el conector pide iniciar sesión, usa las referencias ya recogidas en `~/Claude/referencias-ui/README.md` y anótalo.
4. Pruebas en `YalaTests/AbanicoNombresYFondoYalaIA/` y capturas antes y después en `capturas/`, en claro y oscuro.

## Qué NO hay que tocar

- Qué hace cada opción, el candado de Pro y elegir deslizando el dedo.
- La posición de la mascota encima del «+» y los colores de Manual, Voz e Imagen.
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

Capturas antes y después en claro y oscuro del abanico y de la hoja «Nuevo registro». Los cuatro nombres se leen sin tocar nada, también en un iPhone chico, con letra grande y en los idiomas de nombres más largos. En claro ya no hay círculo blanco sólido. Elegir deslizando el dedo sigue igual. Pruebas en verde y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente en el código; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por Device MCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún PR ajeno. Si otro PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques.
- Textos nuevos en todos los idiomas, en español neutro latinoamericano para es-419.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción (gateway, panel, Supabase, CloudKit, APNs, Sentry) ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
