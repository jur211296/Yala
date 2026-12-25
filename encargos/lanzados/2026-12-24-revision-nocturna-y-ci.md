Yala
# Revisión nocturna y CI: repartir la nocturna de interfaz, un solo aviso sin máquina, no subir solo una rama con PR por entrar y reporte privado de seguridad
---
card: YAL-744
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-24
toca: .github/workflows/qa.yml, .github/workflows/relanzar-no-adquiridos.yml, .github/actions/avisar/action.yml, qa/scripts/ci-ui-tandas.sh, qa/scripts/ci-ui-tiempos.sh, qa/scripts/ci-ui-veredicto.py, qa/ci-ui-tiempos.json, .claude/settings.json, tickets/backlog/nocturna-interfaz-no-cabe-en-14-tandas.md, tickets/backlog/ci-aviso-repetido-por-cada-reintento.md, tickets/backlog/stop-hook-pushes-branches-before-the-tests.md, tickets/done/revision-nocturna-y-ci.md
---

Escrito: 2026-12-24. Jürgen pidió ese día, después de todo lo de 2.4, «un barrido y una subida nueva a TestFlight que asegure que tiene todo 2.4» (t2572u), y al preguntarle qué entra antes eligió «Sumar los 3 lotes de la mañana»: «Lanza también los 3 lotes de la mañana (grupos y saldo, detalles de conciliación y Bandeja, y revisión nocturna y CI) antes del barrido y TestFlight» (t2572s13927). Esta es la tercera de las cinco sesiones: revisión nocturna y CI. No depende de los otros dos lotes (solo toca workflows, scripts del CI y la configuración de hooks del repo), así que puede correr en cuanto haya máquina libre. Después vienen el barrido de 2.4 y el cierre con la nueva subida a TestFlight, que esperan a que cierren los tres lotes.

## Contexto

Hallazgos de cierres del 23 y 24-dic, en la bandeja de hallazgos de Frank (`~/Claude/flota/hallazgos/frank.jsonl` en la Max). Ya entró en `2.4` la bajada del CI a menos de 60 minutos (PR #1704) y los reintentos hasta 6 veces cuando GitHub no da máquina (PR #1691). El `toca:` nombra las zonas probables; confirma dónde vive cada caso y, si está en otro archivo concreto de `.github/` o `qa/scripts/`, tócalo y dilo en el cierre.

## Qué hay que hacer

1. **Repartir mejor la revisión nocturna de pantallas** (`h-e16f20e104`, card YAL-744, `tickets/backlog/nocturna-interfaz-no-cabe-en-14-tandas.md`): la batería de interfaz ya no cabe en 14 tandas; en las noches sanas se cortaban entre 2 y 7, y anoche (nocturna del 24-dic) solo 2 de las 14 partes terminaron bien. Regenera la tabla de tiempos (`qa/scripts/ci-ui-tiempos.sh`, `qa/ci-ui-tiempos.json`, del 19-nov) y reparte en más tandas o de otra forma que quepa, contando que GitHub no siempre da máquinas (`h-15042c3f17`: no dio casi la mitad de los Mac pedidos del 22 al 24-dic). La pista de la card: `qa/scripts/ci-simulador-aligerar.sh` apaga servicios de iOS que Yala no usa y ya lo usan los unit; en el job de interfaz no está probado, y alguna prueba puede necesitar un servicio (widgets, Siri, Salud).
2. **Que una parte sin resultado no salga en verde** (`h-1e3a234cdc`): una tanda que agota su tiempo sin dejar resultado sale en verde aunque no haya probado nada. Que el veredicto (`qa/scripts/ci-ui-veredicto.py`) y el vigilante de la nocturna la marquen como no corrida o en rojo, nunca en verde.
3. **Un solo aviso cuando GitHub no da máquina** (`h-b9f187ca3e`, card relacionada YAL-743, `tickets/backlog/ci-aviso-repetido-por-cada-reintento.md`): el job `aviso` de `qa.yml` manda «la suite no llegó a correr» en cada reintento, hasta 7 por PR. Que calle mientras queden intentos y el rojo sea solo de trabajos sin máquina, y avise una sola vez al agotarlos; un fallo de verdad avisa igual que hoy, en el primer intento.
4. **Que el repo deje de subir cambios solo cuando la rama ya tiene un PR por entrar** (`tickets/backlog/stop-hook-pushes-branches-before-the-tests.md`; Frank lo recomendó en el recordatorio de la mañana y Jürgen aprobó lanzar este lote): el segundo hook `Stop` de `.claude/settings.json` («Pushing unpushed commits...») sube la rama al terminar cada turno aunque las pruebas no hayan corrido y aunque la rama tenga un PR en auto-merge, y lo subido puede entrar sin las pruebas locales. Aplica el ajuste recomendado del ticket: no subir si la rama tiene un PR en auto-merge (preguntarlo con `gh pr view --json autoMergeRequest` antes del push y avisar en pantalla si lo tiene). Lo demás queda igual: una rama nueva se sigue guardando en GitHub y `/cerrar-total` sube la suya como hoy. Pruébalo en seco con una rama de prueba que no tenga PR.
5. **Reporte privado de fallos de seguridad** (`h-f29ec5429a`, opcional): está apagado en el repo, que es público (`gh api repos/jur211296/Yala/private-vulnerability-reporting` devuelve `{"enabled":false}`). Compruébalo; si el token de `gh` puede encenderlo (`gh api -X PUT repos/jur211296/Yala/private-vulnerability-reporting`), enciéndelo y confírmalo. Si pide permiso de dueño que el token no tiene, no lo fuerces: anótalo en el cierre como pendiente opcional, sin bloquear.
6. Si arreglas un ticket del backlog, muévelo a `tickets/done/`. Nota del trabajo en `tickets/done/revision-nocturna-y-ci.md`.

## Qué NO hay que tocar

- El código de la app, la web y los servidores, y lo que cubren las pruebas.
- Máquinas pagadas.
- Los otros dos lotes.

## Cómo se sabe que está bien

- El reparto nuevo de la nocturna deja cada tanda con margen bajo los 110 min según la tabla regenerada (o la nocturna siguiente lo confirma; si no se puede ver esta noche, dilo).
- Una tanda cortada sin resultado ya no sale en verde: pruébalo con `qa/scripts/ci-ui-veredicto-test.sh` o una prueba nueva.
- Un PR que pasa al tercer intento no avisa; uno que agota los intentos avisa una vez; un fallo de verdad avisa en el primero.
- El hook ya no sube una rama con PR en auto-merge y sigue guardando una rama nueva.
- El reporte privado de seguridad queda encendido, o anotado como pendiente opcional con el motivo.
- PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador (si aplica) una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Resuelto sin consultar (sesión nocturna). Nada es vital: son workflows, scripts del CI y un hook, todo reversible.

| Decisión | Elegido | Por qué |
|---|---|---|
| Cuántas tandas | 22 | Con cinco noches de tiempos: 68 min la más larga con la mediana y 81 en la peor noche, contra 110 de tope |
| Aligerar el simulador de interfaz | No, queda en card | No está medido ahí y una prueba podría necesitar un servicio apagado justo antes del barrido de 2.4 |
| Tanda cortada con pruebas corridas | Su trabajo sale en rojo, como la que no corrió ninguna | «Nunca en verde»; con 22 tandas los cortes deberían ser raros |
| Quién decide callar el aviso | El mismo script que decide relanzar | Dos criterios distintos acabarían callando algo que nadie relanza |
| Si no se puede saber si se relanza | Avisa | Callar por error es peor que repetir |
| Hook que sube la rama, si GitHub no contesta | No sube y lo dice | El trabajo sigue en local; subir a ciegas es el riesgo que se quita |
| Vigilante de la nocturna | No se toca | Solo mira si la nocturna nació; quien juzga las tandas es el conteo, el veredicto y el aviso |
