---
id: revision-nocturna-y-ci
status: done
priority: high
area: "ci, qa, tooling, hooks"
created: 2026-12-24
updated: 2026-12-24
card: YAL-744
source: encargo 2026-12-24-revision-nocturna-y-ci
---

# Revisión nocturna y CI: que la batería quepa, que no mienta y que no repita avisos

Para quien usa la app no cambia nada. Cambia lo fiable que es la revisión de cada noche y cuánto molesta el CI.

## 1. La nocturna de interfaz pasa de 14 a 22 tandas

La batería suma hoy ~1.480 min de pruebas, contra 872 en noviembre. Con 14 tandas, entre 2 y 7 se cortaban cada noche a los 110 min.
Tabla de tiempos regenerada con las cinco nocturnas sanas del 11 al 15-dic. Minutos de prueba de la tanda más larga:

| Tandas | Con la mediana | En la peor de esas noches |
|---|---|---|
| 14 (antes) | 106 | 124 |
| 20 | 74 | 86 |
| **22** | **68** | **81** |
| 24 | 62 | 77 |

- La tabla se engañaba sola en dos cosas: una suite cortada a la mitad contaba como corta, y el caso con que se calienta cada tanda
  sumaba 39 min falsos a su suite. Ya no.
- La duración total casi no cambia: ~8 h contra ~7,6 (estimado). Pide 8 máquinas más a GitHub, pero cada una que no llegue deja menos sin probar.
- Los tiempos son del Xcode 27.1. Con el 27.2, que la interfaz usa desde el 24-dic, una tanda suelta fue ~13 % más rápida.
- **Sin confirmar en una noche real.** La nocturna del 24-dic salió antes de este cambio, con 14 tandas. La primera con 22 es la del 25-dic.

La nocturna del 23 al 24-dic (2 de 14 tandas con el trabajo en verde) falló sobre todo por otra causa, ya arreglada: aún corrió con el simulador que
se atasca (el arreglo entró a las 06:28 del 24). Esas dos «verdes» tampoco probaron nada: 0 casos entre las dos.

## 2. Una tanda cortada ya no sale en verde

Al agotar su tope, la tanda no deja resultado y su trabajo salía en verde (la 10 del 24-dic: 110 min, 0 casos). Ahora
sale en rojo y el aviso la nombra: «no ejecutó ningún test» si no terminó ninguno, o «cortada», con cuántos casos hizo y cuál fue el último.
De paso se cierran otros dos huecos:

- Si el runner moría al arrancar, su mensaje de error contaba como «1 prueba» y el trabajo salía en verde (la 11 del 24-dic y dos el 16-dic).
- Una tanda cortada cuyo único rojo estuviera en cuarentena podía darse por buena.

El vigilante de la nocturna no cambia: solo mira si la nocturna nació. Quien juzga las tandas es el aviso de `qa.yml`.

## 3. Un solo aviso cuando GitHub no da máquina

El aviso pregunta al mismo script que relanza. Si va a relanzar, calla; cuando se agotan los 6 relanzamientos, avisa una vez.
Un fallo de verdad avisa en el primer intento. Si no puede saberlo, avisa. Y si el relanzamiento mismo falla, ahora también se avisa.

## 4. El hook no sube una rama con PR en auto-merge

`qa/scripts/stop-subir-rama.sh`, desde el segundo hook `Stop`. Con auto-merge no sube y lo dice en pantalla; una rama nueva se
sigue guardando. Si GitHub no contesta, no sube y también lo dice. Las ramas abiertas antes de este cambio siguen con el hook viejo hasta
que tomen `2.4`.

## 5. Reporte privado de fallos de seguridad

Encendido el 24-dic en GitHub (`private-vulnerability-reporting` contesta `enabled: true`). `SECURITY.md` sigue pidiendo el correo.

## Pruebas

Son scripts del CI, no app: ni build ni simulador. Bancos en verde: conteo, veredicto, reparto, relanzador y dos nuevos, `ci-aviso-test.sh` (corre
los pasos del aviso tal como están en `qa.yml`) y `stop-subir-rama-test.sh`. El modo del aviso se probó además contra ocho corridas de PR y
dos nocturnas reales, sin relanzar nada; ninguna era un caso de callar, que solo está probado con datos simulados.

## Fuera

- Apagar en la interfaz los servicios de iOS que Yala no usa, como ya hacen los unit: `nocturna-interfaz-con-simulador-aligerado`.
