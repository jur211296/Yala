Yala
# La nocturna vuelve a probar la interfaz, y por qué muchos trabajos de PR se cancelan sin máquina
---
card: YAL-713
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: no
toca: .github/workflows/qa.yml, .github/workflows/nocturna-vigilante.yml, qa/scripts/ci-simulador.sh, qa/scripts/ci-ui-tandas.sh, .claude/rules/ci-qa.md, tickets/backlog/nocturna-de-interfaz-sin-pruebas-desde-el-18-dic.md, tickets/done/nocturna-interfaz-vuelve-a-correr.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto

La nocturna es la única que corre todas las pruebas de interfaz. Del 5 al 16-dic corría entre 884 y 1.401 casos por noche; el 19, el 20 y el 22-dic corrió 0, el 18 corrió 99 y el 21, 6. Coincide con la imagen 20261216.0451.1 de GitHub, que atasca el simulador iOS 27.0 (https://github.com/actions/runner-images/issues/15374). Las unitarias ya lo esquivan con iOS 27.2 (`tickets/done/2026-12-17-ci-imagen-nueva-sin-tiempo.md`); la interfaz no puede con el Xcode 27.1 del CI. Detalle: `tickets/backlog/nocturna-de-interfaz-sin-pruebas-desde-el-18-dic.md`.

Visto el 23-dic por la mañana (hora de Lima): la nocturna por `schedule` de hoy (03:51) saltó sus trabajos de interfaz; una corrida lanzada a mano anoche (22:23 del 22-dic) seguía en marcha, con varias tandas de interfaz canceladas y otras en rojo. Míralo tú con datos frescos.

## Qué hay que hacer

1. Hacer que la nocturna vuelva a correr las pruebas de interfaz: revisar si GitHub ya publicó una imagen `xcode-27` posterior a la del 16-dic que no se atasque; si no, probar a compilar y correr la nocturna de interfaz con Xcode 27.2 e iOS 27.2.
2. Además, medir por qué desde el 22-dic muchos trabajos de los PR se cancelan sin que GitHub les asigne máquina, y dejar una propuesta con opciones y costo, **sin aplicarla**.
3. Corregir la frase de `.claude/rules/ci-qa.md` que dice que en esa imagen la interfaz «casi siempre corre», si los datos la desmienten.
4. Puedes lanzar la nocturna a mano con `workflow_dispatch` sobre `qa.yml` para comprobar el arreglo (corre lo mismo que la nocturna). Si el arreglo aún no está en `2.4`, lánzalo desde tu rama si GitHub lo permite, o deja la comprobación anotada para la siguiente nocturna con lo medido hasta ahí.
5. Mueve el ticket `tickets/backlog/nocturna-de-interfaz-sin-pruebas-desde-el-18-dic.md` a `tickets/done/` si queda resuelto, y deja la nota del trabajo en `tickets/done/nocturna-interfaz-vuelve-a-correr.md`.

## Qué NO hay que tocar

- El código de la app, las pruebas en sí, los checks requeridos para mergear y cualquier servicio o máquina de pago.
- No apliques la propuesta sobre los trabajos cancelados sin máquina.
- `gateway/`, `webapp/`, `marketing/`.

## Cómo se sabe que está bien

Una nocturna corre las 14 tandas de interfaz con más de 1.300 casos (o queda medido por qué todavía no, con la siguiente comprobación anotada), y queda un informe corto con la causa medida de los trabajos sin máquina y la opción recomendada. PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Hay imagen nueva?** No: la última `xcode-27-arm64` es la 20261216.0451.1. Se pasa la interfaz a Xcode 27.2 + iOS 27.2.
- **¿Qué trabajos cambian de Xcode?** Solo `ui-build` y `ui`. Los unit frenan los PR y siguen en 27.1.
- **¿Cómo se comprueba?** Rama desechable con el build y las tandas 4 y 5: de día una nocturna entera ocuparía los 5 Mac de los PR.
- **¿Dónde va el informe de los trabajos sin máquina?** En `tickets/done/nocturna-interfaz-vuelve-a-correr.md`. Solo propuesta.
- **¿Se relanzan los PR parados?** No: sería aplicar la propuesta. Se cuentan y se dicen.
