---
card: YAL-42
cierre: cierra-sola
esfuerzo: medium
escrito: 2026-12-25
pruebas-ui: si
toca: tickets/done/maquetas-ofertas-campanas-pro.md
---
# Maquetas: cómo se ven las ofertas y campañas de Yala Pro (2 o 3 propuestas para que Jürgen elija)

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: lo que necesite su input va como maquetas con su visto bueno. YAL-42 ya tiene decidido el cómo: Jürgen eligió el 16-dic la opción A, construir las ofertas y campañas de Yala Pro con lo nuestro (StoreKit 2 y el gateway, sin RevenueCat). Lo que falta antes de codificar es cómo se ven: el encargo de la card dice «Si un texto o pantalla nueva no tiene diseño decidido, deja propuestas visuales y no inventes la UI».

Alcance decidido de A: (1) ofertas promocionales firmadas por el gateway; (2) campañas con fecha (por ejemplo Black Friday) en la configuración remota del gateway: qué oferta, a quién (nunca tuvo, ya estuvo, Pro hoy) y en qué momento, con tope de frecuencia por persona; (3) códigos de oferta: canje desde la página de Pro con la hoja de Apple; (4) ofertas de recuperación (win-back, iOS 18+). Se construye sobre «Volver a Pro» (#1510, `ProHistory` y `TrialOfferDecision`). Lee `docs/propuestas/ofertas-pro-revenuecat/README.md` y `tickets/done/2026-12-15-lote-p15-pro-volver-a-pro-y-ofertas.md`.

Es una sesión de **maquetas y propuesta**: Jürgen elige antes de que nadie toque el código de producción.

## Qué se pide

1. **Referencias de Mobbin (obligatorio, regla de Jürgen del 17-dic).** Busca en Mobbin cómo resuelven otras apps de finanzas y consumo este mismo problema. Cita de 3 a 6 referencias concretas (app y qué se toma de cada una) en el artifact.
2. **2 o 3 propuestas concretas** de cómo se ven las ofertas, con componentes reales de Yala: la página de Pro con una oferta activa (promocional o de campaña con fecha), dónde aparece «¿Tienes un código?» y cómo se ve la oferta de recuperación o la de quien ya estuvo Pro, sin chocar con «Vuelve a Yala Pro». Para cada propuesta, los textos en español neutro latinoamericano y qué ve cada tipo de persona (nunca tuvo, ya estuvo, Pro hoy). Di qué gana y qué pierde cada una.
3. **Capturas reales y fieles del simulador**, de la rama actual (`origin/2.4`), para cada propuesta y para el estado de hoy, en iPhone SE y en un iPhone grande, en claro y en oscuro, y con letra grande donde cambie algo. Revisa cada captura antes de entregarla: que sea de esta rama y de esta propuesta, que no tenga textos superpuestos, cortes raros ni pantallas de otra corrida. Para mostrar una propuesta puedes cambiar el código solo en tu árbol de trabajo, sin subirlo. Si alguna propuesta no se puede montar fiel en el simulador, dilo y explica por qué; no la reemplaces por un dibujo que parezca captura.
4. **Artifact visual interactivo en Claude** (nunca solo Markdown ni PDF): las propuestas lado a lado con sus capturas, el estado de hoy como comparación, las referencias de Mobbin, lo que gana y pierde cada una, y tu recomendación. Tiene que servir para que Jürgen elija.
5. Si dejas nota de cierre en `tickets/done/`, usa `tickets/done/maquetas-ofertas-campanas-pro.md`.

## Qué NO hay que tocar

- El código de producción: no subas cambios en pantallas, modelos ni lógica. Los cambios para las capturas se quedan en tu árbol, sin commit.
- No implementes la propuesta elegida: eso va en otra sesión, después de que Jürgen elija.
- Precios, productos y planes actuales, el flujo de compra normal, la prueba gratis y «Volver a Pro».
- No construyas el endpoint de firma ni la configuración remota: van después del visto bueno.
- `gateway/`, `webapp/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Hay 2 o 3 propuestas concretas de las pantallas de ofertas, cada una con capturas reales y actuales del simulador, y el estado de hoy al lado.
- Ninguna captura tiene textos superpuestos ni es vieja.
- El artifact es visual e interactivo, incluye las referencias de Mobbin y permite elegir.
- El PR, si lo hay, solo trae la nota `tickets/done/maquetas-ofertas-campanas-pro.md` y evidencia; ningún cambio de código de producción. El enlace del artifact queda en la card YAL-42.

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


## Paso 0

Decisiones resueltas antes de montar nada (25-dic-2026, sesión semi, sin nadie delante):

- **¿Sigue vigente?** Sí: en `origin/2.4` (3c7561cc2) no hay ofertas, códigos ni campañas; `Configuration.storekit` tiene vacías las tres listas.
- **Tres propuestas** que difieren en dónde vive la oferta: A dentro del plan, B banda con fecha y aviso del Panel, C hoja propia.
- **Oferta de ejemplo:** anual a $19.99 el primer año en vez de $29.99, «Oferta de Año Nuevo, hasta el 6 de enero». Los precios base son los de prueba de la app. No fija el precio real.
- **Capturas dentro de la app real**, con un argumento de lanzamiento y el código solo en el árbol local. iPhone SE y iPhone 17 Pro Max, claro y oscuro; letra grande en el SE.
- **«Pro hoy»** se enseña con el plan mensual (pasar al anual). Al anual no se le ofrece nada.
- **La hoja de Apple para escribir el código no se dibuja**: la pinta Apple. Se dice en el artifact.
