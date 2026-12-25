---
id: yala-ci-bajo-60-minutos
status: done
priority: high
area: "ci"
created: 2026-12-23
updated: 2026-12-24
source: "encargo 2026-12-24-yala-ci-bajo-60-minutos (YAL-738), del auditor de tiempos del 23-dic"
card: YAL-738
---

# Bajar el CI de un PR de 60 minutos de mediana

## Dónde se iba el tiempo

En pedir máquinas. Cada PR con código necesitaba **cuatro Mac** de GitHub (uno compila y, cuando acaba, tres prueban). Del
22 al 24-dic GitHub no dio máquina al 47 % de esas peticiones ([actions/runner-images#15291][i]) y las demás esperaron 11-42
min de mediana. Un job sin máquina, además, no se relanza hasta que acaba todo el run. Compilar son ~25 min y las pruebas
~40 min de un Mac: eso no cambió esos días.

[i]: https://github.com/actions/runner-images/issues/15291

## Qué cambia

- **Un PR pide dos Mac y le basta uno.** Los dos compilan. Uno empieza por una mitad de las pruebas y el otro por la otra; el
  que acaba coge lo que falte. Si GitHub solo da uno, ese lo corre todo y el PR sale igual.
- **El simulador arranca sin 136 servicios de iOS** que Yala no usa (fondos, widgets, Siri, Salud, Noticias…).
- **Las pruebas son las mismas**: mismo reparto (`ci-unit-tandas.sh`), mismos reintentos y mismo veredicto en `tests`.
- **El Mac del CI corre callado**: sin Spotlight ni los servicios que analizan cierres. La suite entera tardó 32 min frente a
  39 y 45 en el experimento, y 37 frente a 41 en el PR. Una corrida de cada.
- El relanzador de jobs sin máquina solo actúa si faltaron los dos.

## La cuenta

`python3 docs/ci-macos-propuesta/medicion/mediana_pr.py`: de las últimas 60 corridas, las de PR en verde, de que nacen a que
acaban. Es la de la auditoría (reproducida: 18 PR, 102,8 min). **Mezcla los PR de solo documentos** (3 min, 7 de esos 18),
así que se mira siempre también la de los PR con código.

| | Medido antes | Estimado con el cambio |
|---|---:|---:|
| Días normales (18-21 dic), PR con código | 71 min (40 PR) | 57 |
| Días normales, con 7 de 18 PR de documentos | 61 (modelo) | **47** |
| GitHub sin Mac (22-24 dic), PR con código | 361 min (33 PR) | 99 |
| GitHub sin Mac, con 7 de 18 PR de documentos | 188 (modelo) | **66** |

La estimación sortea esperas, fallos de máquina y tiempos de compilar medidos en esos mismos días. Es algo pesimista en días
normales: da 85 donde se midió 71.

**Con GitHub sin Mac no se baja de 60**, y no hay recorte propio que lo logre: solo esperar la máquina y compilar ya
suman eso. Haría falta un Mac propio o de pago, que quedaba fuera del encargo.

**Medido en el propio PR ([1704][pr]), con GitHub todavía corto de Mac.** Con un solo Mac: verde en 57 min ([run][r1]; 5 de
espera, 3 de compilar porque el PR no toca Swift, 41 de pure-logic y 4 de context-based). Con el diseño final: verde en
**45 min** ([run][r2]) aunque GitHub no dio el Mac principal; el ayudante corrió las dos mitades (20 y 17 min) y
context-based (3). Es un PR sin Swift: uno que compile de verdad suma lo que tarde el build.

[pr]: https://github.com/jur211296/Yala/pull/1704
[r1]: https://github.com/jur211296/Yala/actions/runs/51668003164
[r2]: https://github.com/jur211296/Yala/actions/runs/51681611396

## Lo que se probó y no sirve

| Idea | Resultado en el runner (3 núcleos, 7,5 GB) |
|---|---|
| 3 simuladores a la vez en un Mac | 8 094 de 20 357 pruebas en 45 min, carga ~700 |
| 2 simuladores a la vez | 18 474 en 45 min |
| 1 simulador, todo seguido | todas en 39-46 min: es lo que se queda |
| Compilar sin información de depuración | En la Mini, 534 s frente a 475; la memoria, casi igual |
| Dos Mac obligatorios por PR | Modelo, PR con código: 61 min en días normales, 168 con escasez (lo elegido, 57 y 99) |
| Un solo Mac | Modelo: 72 y 117. En un día normal no mejora lo de antes (71) |
| Un Mac fijo y otro que solo ayuda | A la primera corrida, GitHub dio el ayudante y no el fijo, y el PR se quedó esperando: por eso vale cualquiera |
| Quitarle trabajo a la app durante las pruebas | El 99 % de la CPU son las pruebas; no pinta casi nada |

## Lo que queda

- **Volver a medir** con una semana de PR: `mediana_pr.py --corridas 300 --desde 2026-12-26`.
- Tres suites suman el 18 % de las pruebas: `CorteDelHeroTests` (un solo caso, 60 s en la Mini), `Avisos24AprobarAplicarTests`
  y `LoteL30DeshacerTests`.
- La suite de StoreKit `VolverAProSandboxTests` falla siempre a la primera y pasa al repetirla: 1-2 min por corrida.
- La nocturna ocupa 4 de los 5 Mac de la cuenta. Aligerar también su simulador no está probado.
