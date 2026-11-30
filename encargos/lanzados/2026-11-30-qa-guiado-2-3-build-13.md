Yala
# QA guiado en vivo con Jürgen de la 2.3 build 13: lo que falta probar en iPhone
---
toca: docs/qa/qa-guiado-2-3-build-13/,tickets/backlog/2026-11-30-qa-guiado-2-3-build-13.md,tickets/done/2026-11-30-qa-guiado-2-3-build-13.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/pulido-2-3-texto-grande-limpieza-y-aviso-otra-moneda, Yala/pruebas-inestables-y-lentas-2-3
---

Pedido de Jürgen (30-nov, 16:30 Lima): cuando cierre todo lo que está en cola, una sesión que lo lleve a hacer el QA de la 2.3 build 13, solo lo que falta probar. Jürgen lo pidió explícitamente, así que esta sesión abre `/qa-guiado`.

## Contexto
- La build 13 ya está en TestFlight (`docs/qa/testflight-2-3-13/notas-que-probar.txt`). El barrido previo dejó la tanda en `docs/qa/barrido-2-3-antes-build-13/tanda.md` y la lista en `lista.md`. Tandas anteriores de 2.3: `docs/qa/tanda-qa-jurgen-2.3-*.md`.
- Las cards «in qa» de 2.3 en el tablero son el resto de lo pendiente de probar.

## Qué se pide
1. `git fetch` y trabaja sobre `origin/2.3`. Arma el guion con: la tanda del barrido de la build 13, las notas de TestFlight y las cards de 2.3 en «in qa». Quita lo que ya se probó en tandas anteriores o se cerró con evidencia, y lo que el simulador o las pruebas ya cubren. Solo queda lo que pide un iPhone real: iCloud real, login con Apple/Google, dos dispositivos, compras, dictado, notificaciones, etc. Accesibilidad y casos límite muy raros no entran.
2. Corre `/qa-guiado` con Jürgen delante, un paso a la vez, con «Llevamos N de M», todo en texto plano y en español neutro latinoamericano. Primero TestFlight build 13 en el iPhone de QA; lo que no esté en la build 13 (mergeado después), en Yala Dev desde 2.3. El iPhone personal de Jürgen queda fuera salvo que él lo pida.
3. Cada bug: card de 2.3 con prioridad según gravedad y cierre autónomo; si es grave, primero mídelo contra la versión publicada. Cada prueba que pase: mueve su card de «in qa» a done con la evidencia.
4. Si Jürgen corta antes de terminar, deja en el doc lo que falta y cierra igual.

- Puedes usar el iPhone 14 real por DeviceMCP. En la Max puedes usar un segundo simulador además del de otra sesión; en la Mini, uno solo.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código en este PR: los bugs van a cards.
- Nada de producción ni de App Store Connect. No subas builds.
- Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- `docs/qa/qa-guiado-2-3-build-13/` con lo probado, el resultado y lo que falta, más un artifact visual de Claude con el resumen (no Markdown, PDF ni texto plano), enlazado en «Qué salió».
- Cards «in qa» de 2.3 actualizadas; cards de bugs nuevos creadas.
- Un PR contra 2.3 en auto-merge.
- Al terminar con Jürgen, `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano.

## Paso 0

- Base: `origin/2.3` en el merge de la build 13 (c52eabe01e). La build 13 de TestFlight trae todo lo mergeado: no hace falta Yala Dev salvo para staging.
- Dispositivo: iPhone 14 de QA (00008110-001A35A6267A401E), hoy con Yala 2.3 (12) y Yala Dev 2.3 (12). El iPhone 18 Pro Max personal queda fuera.
- Guion (10 escenarios): montaje A (correo del banco: push, IA sin Pro, un solo aviso, avisos que se limpian), montaje B (dictado de Dividir una boleta) y los cuatro montajes de las builds 7 y 8 que nunca se corrieron (entrar con Apple en la app y la web, Conecta tu IA, Pro con Sandbox, Volver a tu iCloud).
- Fuera del guion: vistos buenos sin iPhone (gastos hormiga, logos, sugerencias, Yala IA medio de pago, estilos de la bienvenida, repartir un recibo), lo que espera infraestructura (buzón, telemetría, gateway, MCP), accesibilidad y texto grande, y lo que el barrido de la build 13 cerró por pruebas. «Añadir e invitar a una persona» queda fuera: producción sigue en Grupos v3 hasta desplegar (barrido, hallazgo 2).
- Las 49 cards «FUERA» del chequeo se le dicen a Jürgen en una línea; él decide.

## Resultado

- Pasaron 9 de 10 en el iPhone 14 con la build 13 (dos, Pro con Sandbox y Volver a tu iCloud, dadas por buenas por Jürgen sin repetir).
- Falló el dictado de «Dividir una boleta», con dos cards de 2.3; su card sigue en qa.
- 10 cards nuevas (5 de 2.3, 5 de 2.4). Detalle: `docs/qa/qa-guiado-2-3-build-13/guion.md`.
- Con OK de Jürgen se revisaron las 43 cards fuera del guion: 38 a done, 5 siguen en qa con nota.
