Yala
# Barrido QA profundo de Yala 2.3 antes de la build 14: último barrido antes de producción
---
toca: docs/qa/barrido-2-3-profundo-antes-build-14/,YalaTests/BarridoQA23Profundo14/,YalaUITests/BarridoQA23Profundo14/,tickets/backlog/2026-11-30-barrido-qa-2-3-profundo-antes-build-14.md,tickets/done/2026-11-30-barrido-qa-2-3-profundo-antes-build-14.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/arreglo-compilacion-pulido-2-3, Yala/primeros-pasos-bugs-qa-guiado-2-3, Yala/dividir-boleta-y-compartido-bugs-qa-guiado-2-3, Yala/activar-parte-personal-con-bienvenida-2-3, Yala/cursor-del-monto-campos-fuera-del-lote-2-3
---

Pedido de Jürgen (30-nov, noche): un último barrido profundo de QA antes de subir la build 14, que él prueba mañana y que da paso a producción de 2.3 por la mañana. Regla dura: siempre hay barrido justo antes de cada TestFlight. Esta es la penúltima sesión de la noche; la última es `testflight-2-3-build-14`.

## Contexto
- En TestFlight está la 2.3 (13). Desde entonces entraron en 2.3 el pulido (textos grandes, contraste, aviso con otra moneda), las pruebas estables y rápidas, y los lotes de esta noche: Primeros pasos, Dividir una boleta y Compartido, activar la parte personal con la bienvenida, y el cursor del monto. Saca la lista real con `git log` desde el commit de la build 13 (`docs/qa/testflight-2-3-13/`).
- Antes: `docs/qa/barrido-2-3-antes-build-13/` y `docs/qa/qa-guiado-2-3-build-13/` (lo que ya se probó con Jürgen en el iPhone; no lo repitas).
- Es profundo porque es el último antes de producción: cubre lo nuevo a fondo y repasa los flujos que no pueden fallar en la tienda.

## Qué se pide
1. `git fetch` y trabaja sobre `origin/2.3`. Con `gh pr list --base 2.3` anota los PR abiertos y su estado.
2. **Lo nuevo desde la build 13**, a fondo en simulador y en el iPhone 14 por DeviceMCP: cada arreglo de la noche con su caso de la card, claro y oscuro, y texto grande en lo que cambió.
3. **Flujos críticos de punta a punta** (un recorrido de usuario nuevo y uno de usuario que vuelve): primer arranque y Primeros pasos, registrar un gasto a mano y por voz y foto, presupuestos, pagos planificados, Panel y Estadísticas, Compartido y «Dividir una boleta» por foto, voz y texto sin Pro, correo automático, cierre de sesión y nueva entrada, y que nada de Compartido pida Pro. Lo que ya prueba una prueba automática en verde no se repite a mano. Lo que de verdad pide dos dispositivos, iCloud real, compra o login real no entra: va a la lista de «para el iPhone de Jürgen».
4. **Reglas del barrido:** ante un fallo grave, mídelo primero contra la versión publicada. Todo bug: card de 2.3 con prioridad según gravedad y cierre autónomo; no los arregles aquí. Si un fallo bloquea la subida de la build 14, anótalo como `BLOQUEANTE:` en el cierre y en el ticket con evidencia, pero cierra igual y sin esperar respuesta (la subida decide con eso).
5. **Cards de 2.3:** ninguna debe quedar abierta salvo las «in qa». Lista en el cierre las que sigan abiertas con su estado.
6. Corre solo las pruebas que toca cada cambio; la suite completa, una sola vez al final y anota cada prueba en rojo (clase, caso, log) en el ticket. Si una prueba falla 2 veces por timeout, anótala como inestable. Tope de 60 min en pruebas de interfaz.
7. **Entrega:** artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado, los hallazgos, las cards creadas, las pruebas en rojo, las cards abiertas y una lista corta «para probar tú mañana en la build 14». Enlázalo en «Qué salió».
- Puedes usar el iPhone 14 real por DeviceMCP. En la Max puedes usar un segundo simulador además del de otra sesión; en la Mini, uno solo.
- Pipeline serial: limpiar, compilar con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar, apagarlo. Al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; no toques las de un worktree vivo.
- Ninguna espera de más de 3 min sin escribir avance. Si el PR de algún lote de la noche sigue abierto, no lo esperes: anótalo y prueba sobre lo mergeado.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código de la app en este PR: los bugs van a cards. Nada de producción ni de App Store Connect. No subas builds. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- `docs/qa/barrido-2-3-profundo-antes-build-14/` con lo probado y su resultado, y el ticket con las pruebas en rojo.
- Un PR contra 2.3 en auto-merge. Espera como máximo ~5 min por si choca con otro PR y cierra sin esperar el CI.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, sesión nocturna, Mini): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Sobre qué código se prueba?** → Sobre una integración local de `origin/2.3` (merge de la ficha de la App Store,
30-nov 22:01) más los cuatro PR de la noche que seguían abiertos en auto-merge con el CI en curso (Primeros pasos,
Dividir una boleta, activar la parte personal y cursor del monto con el logo propio). Se mezclan sin conflicto.
Por qué: la build 14 los lleva si su CI termina en verde, y el encargo pide probar cada arreglo de la noche. Probar solo
lo mergeado dejaba fuera todo lo nuevo. No se espera a ninguno. Alternativa descartada: probar solo `origin/2.3`.

**D2 · Scheme** → `Yala Dev` (Debug-Dev) para unitarias e interfaz. Por qué: un solo build en la Mini.

**D3 · Suite completa** → la unitaria entera (`YalaTests`) una vez al final, sobre la integración. La de interfaz entera
(373 clases) no cabe en el tope: vale la corrida completa de CI despachada sobre `2.3` tras el pulido (unitaria verde y
14 tandas de interfaz). En local, las pruebas de interfaz nuevas de la noche y las de los flujos críticos.

**D4 · Tope de interfaz** → el encargo da 60 min y el pie de `lanzar-sesion` 30. XCUITest apunta a 30; el resto del
margen va a recorridos a mano en el simulador y en el iPhone 14.

**D5 · iPhone 14** → se instala Yala Dev de la integración encima de la Yala Dev 2.3 (12). La Yala de TestFlight (2.3
build 13, la cuenta real de Jürgen) no se toca.

**D6 · Bugs** → card de 2.3 con prioridad por gravedad y cierre autónomo; ningún arreglo en este PR. Un fallo grave se
mide primero contra la build publicada.
