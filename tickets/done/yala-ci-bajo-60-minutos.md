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

- **Un Mac basta para el verde.** `unit` compila, corre la primera mitad de pure-logic y context-based. `unit-ayudante`
  compila a la vez y se queda la segunda mitad si llega antes; si GitHub no lo da, `unit` la corre y nadie lo espera.
- **El simulador arranca sin 136 servicios de iOS** que Yala no usa (fondos, widgets, Siri, Salud, Noticias…).
- **Las pruebas son las mismas**: mismo reparto (`ci-unit-tandas.sh`), mismos reintentos y mismo veredicto en `tests`.
- El relanzador de jobs sin máquina ya no gasta intentos en el ayudante.

## La cuenta

`python3 docs/ci-macos-propuesta/medicion/mediana_pr.py`: de las últimas 60 corridas, las de PR en verde, de que nacen a que
acaban. Es la de la auditoría (reproducida: 18 PR, 102,8 min). **Mezcla los PR de solo documentos** (3 min, 7 de esos 18),
así que se mira siempre también la de los PR con código.

| | Medido antes | Estimado con el cambio |
|---|---:|---:|
| Días normales (18-21 dic), PR con código | 71 min (40 PR) | 64 |
| Días normales, con 7 de 18 PR de documentos | 61 (modelo) | **56** |
| GitHub sin Mac (22-24 dic), PR con código | 361 min (33 PR) | 115 |
| GitHub sin Mac, con 7 de 18 PR de documentos | 188 (modelo) | **76** |

La estimación sortea esperas, fallos de máquina y tiempos de compilar medidos en esos mismos días. Es algo pesimista en días
normales: da 85 donde se midió 71.

**Con GitHub sin Mac no se baja de 60**, y no hay recorte propio que lo logre: solo esperar la máquina y compilar ya
suman eso. Haría falta un Mac propio o de pago, que quedaba fuera del encargo.

**Medido en el propio PR ([1704][pr]), con GitHub todavía corto de Mac.** Con un solo Mac: verde en 57 min ([run][r1]; 5 de
espera, 3 de compilar porque el PR no toca Swift, 41 de pure-logic y 4 de context-based). La corrida con ayudante está en la
descripción del PR y en la página del antes y después.

[pr]: https://github.com/jur211296/Yala/pull/1704
[r1]: https://github.com/jur211296/Yala/actions/runs/51668003164

## Lo que se probó y no sirve

| Idea | Resultado en el runner (3 núcleos, 7,5 GB) |
|---|---|
| 3 simuladores a la vez en un Mac | 8 094 de 20 357 pruebas en 45 min, carga ~700 |
| 2 simuladores a la vez | 18 474 en 45 min |
| 1 simulador, todo seguido | todas en 39-46 min: es lo que se queda |
| Compilar sin información de depuración | En la Mini, 534 s frente a 475; la memoria, casi igual |
| Dos Mac fijos por PR | Modelo: 66 min en días normales, 177 con escasez (el ayudante, 64 y 115) |
| Un solo Mac | Modelo: 79 y 125. En un día normal sería peor que lo de antes |
| Quitarle trabajo a la app durante las pruebas | El 99 % de la CPU son las pruebas; no pinta casi nada |

## Lo que queda

- **Volver a medir** con una semana de PR: `mediana_pr.py --corridas 300 --desde 2026-12-26`.
- Tres suites suman el 18 % de las pruebas: `CorteDelHeroTests` (un solo caso, 60 s en la Mini), `Avisos24AprobarAplicarTests`
  y `LoteL30DeshacerTests`.
- La suite de StoreKit `VolverAProSandboxTests` falla siempre a la primera y pasa al repetirla: 1-2 min por corrida.
- La nocturna ocupa 4 de los 5 Mac de la cuenta. Aligerar también su simulador no está probado.
