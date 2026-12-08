# CI de macOS: por qué cada PR tarda cerca de una hora, y qué hacer (1-dic-2026)

Solo propuesta: no cambia workflows, runners ni tests. Lo decide Jürgen.

## Aplicado (1-dic-2026)

Jürgen eligió lo recomendado el 1-dic. **Aplicadas las opciones 1 y 2**, a 0 USD; las demás no se tocan.

- **1 · El push a 2.3 solo compila.** Corre el build y guarda la caché; no corre las tres tandas de
  unit. `tests` sale verde si compiló y rojo si no. Las unit del commit del merge las corre la
  nocturna esa noche. Los PR no cambian: `tests` sigue siendo build + tres tandas y sigue frenando el
  merge. El push a `1.0` (hotfix) sigue corriendo todo. Detalle: «EL PUSH A LA RAMA DE TRABAJO SOLO
  COMPILA» en `.github/workflows/qa.yml`.
- **2 · Nocturna con `max-parallel: 4`** en las tandas de UI (antes 3).
- **Seguimiento:** medir una semana después (hacia el 8-dic) con los mismos scripts de `medicion/`:
  consumo de macOS, cola de un PR y hora de fin de la nocturna. Card «Medir el CI de macOS una semana
  después de aplicar push solo compila y nocturna con 4». Hecho el 8-dic: «Medido el 8-dic», abajo.

## Medición del 8-dic: cómo se prepara (3-dic-2026)

Las dos opciones entraron en `2.3` el 1-dic a las 21:20 de Lima. La semana que se compara es **del 2-dic
00:00 al 8-dic 00:00 de Lima** (6 días completos; las cifras por día se dividen por 6). Se mide el 8-dic,
no antes: el 3-dic solo había un día y medio de datos, y no se dan cifras parciales.

Los dos scripts ya aceptan la ventana (antes llevaban el 24-nov fijo):

```
mkdir -p /tmp/medicion-8-dic && cd /tmp/medicion-8-dic
python3 <repo>/docs/ci-macos-propuesta/medicion/bajar_runs.py 2026-12-01
python3 <repo>/docs/ci-macos-propuesta/medicion/cifras.py 2026-12-02 2026-12-08
```

Sin argumentos, `cifras.py` repite la semana de la propuesta (24-nov al 1-dic). El resultado va a
`medicion/cifras-2026-12-02-al-07.json` y a una tabla aquí, al lado de la de «Lo medido».

**Tres cosas cambiaron a la vez, y hay que separarlas al leer:**

- **Desde el 2-dic casi todo el trabajo va a `2.3.1` y `2.4`, no a `2.3`** (Apple revisa la 2.3). El push a
  esas dos ramas corre las tres tandas de unit enteras, como `1.0`: la opción 1 solo recorta el push a `2.3`,
  que ya casi no recibe nada. Por eso `cifras.py` saca ahora `min_macos_push_por_rama`. Si el consumo del push
  no baja, la causa es esta, no que la opción 1 no sirva. Medido el 2-dic, como ensayo del script: 170 min de
  push a `2.3.1` y 48 a `2.3` (un día; no es la cifra de la semana).
- **La nocturna solo cubre `2.3`**: lo que entra en `2.3.1` y `2.4` no tiene UI nocturna. Eso baja el
  consumo de la nocturna sin que sea mérito de `max-parallel: 4`. La hora de fin (`nocturnas` en el JSON)
  sí dice si la opción 2 sirve.
- **Menos PR por día** mientras se reordena el trabajo por ramas: compara colas y p90, no totales.

**Criterio** (card «Medir el CI de macOS una semana después…»): si el p90 de un PR que compila sigue por
encima de ~60 min, se le propone a Jürgen la opción 6 con las cifras.

**Página visual para decidir, con un sí / no / después por opción:**
https://claude.ai/artifact/KMLqvXT2rWpDyaF2kV2mGC (su fuente es `propuesta.html`).

## Medido el 8-dic (semana del 2 al 7-dic)

Ventana: del 2-dic 00:00 al 8-dic 00:00 de Lima, 6 días. Comandos de «Medición del 8-dic»; resultado en
`medicion/cifras-2026-12-02-al-07.json`. Medido el 8-dic a la 01:30 de Lima.

| Qué | 24-nov al 30-nov (antes) | 2-dic al 7-dic (después) |
|---|---|---|
| Consumo de macOS, por día | 4 250 min | **3 727 min** (−12 %) |
| · PR | 1 581 | 1 628 |
| · Nocturna | 1 578 | 1 566 (incluye 2 979 min de una corrida manual de día, el 4-dic, cancelada) |
| · Push | 1 091 | **532** (−51 %; casi todo a `2.3.1`: 2 947 de 3 191 min) |
| PR que compila, de nacer a `tests` | p50 59 · p90 112 · máx 211 min (105 PR) | p50 **67** · p90 **194** · máx 312 min (91 PR) |
| Cola del build de un PR | p50 0,1 · p90 25 · máx 64 min | p50 0,1 · p90 **37** · máx 147 min |
| Cola de una tanda de unit de un PR | p50 0,1 · p90 36 · máx 110 min | p50 **5,1** · p90 **78** · máx 189 min |
| Jornada (07-21 Lima) con los 5 macOS ocupados | 15,7 % | 14,6 % (con 0 ocupados: 23 % → 32 %) |

Consumo por día (min de macOS):

| Día | PR | Nocturna | Push | Total |
|---|---|---|---|---|
| 2-dic | 362 | 1 744 | 218 | 2 324 |
| 3-dic | 2 492 | 1 393 | 1 263 | 5 148 |
| 4-dic | 3 148 | 1 790 | 774 | 5 712 |
| 5-dic | 1 328 | 1 671 | 341 | 3 341 |
| 6-dic | 1 040 | 1 604 | 269 | 2 914 |
| 7-dic | 1 399 | 1 195 | 327 | 2 921 |

Hora de fin de la nocturna (Lima). Las corridas de las 05:30 que acaban en un minuto son el `schedule`,
que ya no hace nada; la nocturna real es la que se lanza por `workflow_dispatch` hacia las 22:00.

| Noche | Antes (24-nov al 30-nov) | Después |
|---|---|---|
| 1 | 24→25-nov 06:18 | 2→3-dic 06:38 (sobre `2.3`) |
| 2 | 25→26-nov 08:22 | 3→4-dic 06:23 (`2.3`, cancelada) |
| 3 | 26→27-nov 06:47 | 4→5-dic 06:40 (`2.3.1`) |
| 4 | 27→28-nov 05:13 | 5→6-dic 05:41 |
| 5 | 28→29-nov 05:05 | 6→7-dic 04:56 |
| 6 | 29→30-nov 07:27 | — |
| 7 | 30-nov→1-dic 09:24 | — |

**Cómo se lee:**

- **La opción 1 funciona:** el push gasta la mitad. Lo que queda es casi todo el push a `2.3.1`, que sigue
  corriendo las tres tandas (como `1.0`), tal como avisaba «Tres cosas cambiaron a la vez».
- **La opción 2 funciona:** la nocturna termina antes de las 07:00 todas las noches (antes, 3 de 7 pasaban
  de las 07:00 y una llegó a las 09:24), con el mismo consumo.
- **El PR no mejora, empeora:** p90 de 194 min, el triple del umbral de ~60. Las tandas de unit esperan
  más (p90 de cola 36 → 78 min) aunque la jornada no está más llena: los picos del 3 y 4-dic (5 100 y
  5 700 min, con lotes grandes de PR a la vez y la corrida manual de día) se llevan la cola. Además, 42 de
  163 corridas de PR se cancelaron (un push nuevo al mismo PR), y esas plazas se gastaron igual.

**Criterio cumplido para proponer la opción 6** (más plazas con GitHub Enterprise Cloud, tabla de
«Opciones»): el p90 de un PR que compila sigue por encima de ~60 min. Queda propuesta para Jürgen; no se
aplica nada.

## Cómo se midió

- API de Actions de `jur211296/Yala`, workflow `QA` (`qa.yml`): **331 runs** del 24-nov al 1-dic
  (199 de PR, 118 de push a 2.3, 9 nocturnas lanzadas por el vigilante, 5 del cron de respaldo) y
  los tiempos de cada job y de cada paso. Las cifras van del lunes 24-nov 00:00 al lunes 1-dic 00:00
  de Lima (7 días).
- Logs completos de tres builds del 1-dic (dos PR y un push) para ver qué se recompila.
- Un job repetido por «Re-run» aparece dos veces en la API con los mismos tiempos: se cuenta una vez.
- Scripts y cifras: `medicion/bajar_runs.py` (baja runs y jobs) y `medicion/cifras.py` (las cuentas).
  El resultado está en `medicion/cifras-2026-11-24-al-30.json`.

## Lo medido

**No es un solo trabajo de macOS a la vez: son cinco**, el tope de GitHub para cuentas Free, Pro y
Team (Enterprise llega a 50). En la semana nunca hubo más de 5 a la vez, y el 1-dic a las 09:30 había
5 corriendo y 6 en cola.

La sensación de «uno a la vez» tiene otra causa: **un PR que compila ocupa 1 macOS ~26 min (build) y
después 3 a la vez ~22 min (las tandas de unit)**. Con cinco plazas cabe un PR en fase de pruebas y dos
compilando. El siguiente espera.

| Qué | Valor |
|---|---|
| PR que compila, de nacer a `tests` | p50 **59 min** · p90 112 · máx 211 (105 PR) |
| PR solo de docs | ~2 min (no usa macOS) |
| Cola del build de un PR | p50 0,1 · p90 25 · máx 64 min |
| Cola de una tanda de unit de un PR | p50 0,1 · p90 36 · máx 110 min |
| Jornada (07-21 Lima) con los 5 macOS ocupados | 15,7 % del tiempo; con 4 o 5, 27 % |
| Consumo de macOS | 4 250 min/día: PR 37 %, nocturna 37 %, push a 2.3 26 % |

### Cuatro causas, por peso

1. **El push a 2.3 repite todo tras cada merge.** 83 pushes compilaron en la semana: 2 150 min de
   build y **5 487 min de tandas de unit** (un 18 % de todo el macOS) para volver a correr las mismas
   pruebas que el PR acababa de pasar.
2. **La caché se restaura pero casi no recorta.** Restaurar tarda 1,9 min y el build de un PR sigue en
   **24 min de mediana**: 93 de 135 builds de PR pasaron de 18 min. En los logs del 1-dic, el build de
   25 min recompiló `YalaTests` entero (847 de sus 853 ficheros dejaron línea de compilación) y el de
   10 min solo tocó dos. Las pruebas importan la app con `@testable import`, y cualquier cambio que
   ellas vean del módulo de la app las vuelve a compilar todas (inferido de los logs; lo describía ya
   `.claude/rules/ci-qa.md`, «el build recompila todas las pruebas unitarias»).
3. **La nocturna se mete en la mañana.** Nace entre las 20:03 y las 22:53 y en 5 de 9 noches terminó
   después de las 07:00 (07:27, 08:22, 09:14, 09:24 y 11:57). Son 1 393 min de macOS a la semana
   dentro de la jornada, con 3 plazas suyas (`max-parallel: 3`). Sus 14 tandas de interfaz esperan
   126 min de mediana en su propia cola.
4. **Los rebases relanzan el CI entero.** 84 ramas de PR con código produjeron 150 runs que compilan:
   66 de más, la mayoría tras rebasar por los índices compartidos. Los runs sustituidos y cancelados
   gastaron además 1 769 min de macOS.

Fijos de cada tanda: arrancar el simulador cuesta 3,8-4 min p50 (×3 por PR).

## Opciones

| # | Opción | Ahorro estimado | Coste | Riesgo |
|---|---|---|---|---|
| 1 | **Push a 2.3: solo compilar y guardar la caché**, sin las tres tandas | −5 500 min/sem (−18 %); 3 plazas libres ~25 min tras cada merge | 0 USD · ~2 h | El commit del merge no repite las unit; las corre la nocturna esa misma noche |
| 2 | **Nocturna con `max-parallel: 4`** (hoy 3) | Termina ~1,5-2 h antes: fuera de la jornada casi todas las noches (estimado) | 0 USD · ~1 h | De noche, un PR tiene 1 plaza en vez de 2 |
| 3 | **Que un cambio no recompile todas las pruebas** (sacar la lógica pura a un paquete o módulo propio y probarlo allí) | Build de PR de ~24 a ~10 min en ~2 de cada 3 PR: −14 min por PR y ~−1 900 min/sem | 0 USD · varios días | Refactor grande del proyecto; va con su card y maqueta de estructura |
| 4 | **Repetir solo lo que cambió tras un rebase de índices** (si desde el último verde solo cambiaron `docs/`, `tickets/` o el índice de cobertura, reusar el veredicto) | Parte de los 66 runs de más | 0 USD · ~1 día | Hay que probar bien la regla: un falso «no cambió nada» deja pasar código sin pruebas |
| 5 | **Dos tandas en vez de tres** | Un PR ocupa 2 plazas: caben dos PR en pruebas | 0 USD · ~1 h | Cada PR +8 min aprox.; no lo recomiendo solo |
| 6 | **Más plazas: repo en una organización con GitHub Enterprise Cloud** | Tope de 5 a 50 macOS: la cola desaparece | ~21 USD por usuario al mes (precio de lista, a confirmar). Los minutos siguen gratis en un repo público | Hay que transferir el repo: Vercel, secretos, reglas, webhooks y los scripts que nombran `jur211296/Yala` |
| 7 | Runner propio en la Mini o la Max | Plazas extra sin tope de GitHub | 0 USD | Repo público (código de terceros en la Mac) y la Mini ya corre los simuladores de las sesiones. No recomendado |

## Recomendación

**1 y 2 ya, a 0 USD**: atacan las dos causas que más pesan en la jornada y no tocan lo que frena el
merge (`tests` sigue igual en los PR). Con las dos, ~18 % menos minutos de macOS y la mañana libre
de nocturna casi todas las noches (estimado).
**3, como card aparte**: es lo único que baja el tiempo de cada PR, pero es un refactor del proyecto.
**6 solo si, tras 1 y 2, el p90 de un PR sigue por encima de ~60 min**: es la única que quita la cola de
raíz, y la decisión es de gasto y de mover el repo.

## Lo que no se pudo medir

- La factura de Actions (a `gh` le falta el permiso `user`). El repo es público y usa runners de GitHub
  estándar, así que lo esperable es 0 USD; se confirma en Settings → Billing.
- El efecto exacto de 1 y 2 en la cola: es una estimación sobre el consumo de la semana, no una
  simulación.

Fuentes de los límites y precios: [límites de Actions](https://docs.github.com/en/actions/reference/limits),
[precios de runners](https://docs.github.com/en/billing/reference/actions-runner-pricing).
