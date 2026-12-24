Yala
# CI: el relanzado automático reintenta hasta 6 veces cuando GitHub no da máquina
---
card: YAL-720
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
toca: .github/workflows/relanzar-no-adquiridos.yml, qa/scripts/relanzar-no-adquiridos.py, qa/scripts/relanzar-no-adquiridos-test.sh, tickets/done/ci-reintentos-hasta-6-veces.md
---

Escrito: 2026-12-23. Jürgen dio el OK ese día en su 1:1 (t2562u: «Como recomiendes todo. Lo importante es tener un TestFlight con todo dentro al final.»). Esta sesión va **antes del barrido final de 2.4 y del cierre con TestFlight**, para que los PR de 2.4 que hoy quedan frenados porque GitHub no les da máquina entren solos antes de la subida.

## Contexto

- El 22-dic, 79 trabajos macOS se cancelaron sin máquina asignada y 99 corrieron. El relanzado automático (`qa/scripts/relanzar-no-adquiridos.py` y `.github/workflows/relanzar-no-adquiridos.yml`) actúa solo en el primer intento (`run_attempt` 1): si GitHub vuelve a fallar, el PR queda rojo hasta el destrabe de la noche.
- Hoy hay 11 PR de 2.4 terminados que no entran solo por eso, sin conflictos.
- El informe del PR #1688 (opción A) recomienda subir a 6 intentos, solo para trabajos que nunca arrancaron (no gastan minutos), y estima que así pasaría solo el 95 % de los PR, frente al 35 % de hoy. Léelo con `gh pr view 1688 -R jur211296/Yala`.

## Qué hay que hacer

1. Sube el límite del relanzado automático de 1 a **6 intentos**, solo cuando el trabajo nunca arrancó (cancelado sin máquina). Un trabajo que falló de verdad no se relanza.
2. Cubre también la revisión nocturna si usa el mismo script o flujo.
3. Amplía `qa/scripts/relanzar-no-adquiridos-test.sh`: hasta 6 intentos se relanza; en el 7.º ya no; un fallo real no se relanza; la nocturna queda cubierta.
4. Deja la nota del trabajo en `tickets/done/ci-reintentos-hasta-6-veces.md`.

## Qué NO hay que tocar

- Las pruebas y lo que cubren, el tope de gasto (sin máquinas pagadas) y el código de la app.
- `.github/workflows/qa.yml` salvo que sea imprescindible para el límite; si lo es, haz el cambio mínimo y dilo.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cómo se sabe que está bien

Un trabajo sin máquina se relanza hasta 6 veces, uno que falló de verdad no se relanza, la nocturna también queda cubierta y la prueba del script lo demuestra. PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Si hace falta compilar, compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿«Hasta 6» son 6 intentos o 6 relanzamientos?** 6 relanzamientos: caer del intento 1 al 6 relanza; el 7.º ya no. Es lo que pide el punto 3 del encargo.
- **¿Qué cuenta como nocturna?** `schedule` y el `workflow_dispatch` sobre la rama por defecto (así la lanza el vigilante). Un lanzamiento a mano en otra rama sigue fuera.
- **Nocturna con fallos de verdad y varias tandas sin máquina:** de una en una. Relanzar los fallidos repetiría los de verdad.
- **¿Hasta qué hora se relanza la nocturna?** 12 h desde que nace. De día le quitaría hasta 4 de los 5 Mac a los PR. Asumido; se cambia en una constante.
- **PR con un fallo de verdad y varios sin máquina:** sigue como estaba, no relanza.
- **`qa.yml`:** no se toca.
