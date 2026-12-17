---
id: 2026-12-17-ci-imagen-nueva-sin-tiempo
status: done
priority: high
area: ci
created: 2026-12-17
updated: 2026-12-17
source: YAL-556
---

# Las tandas de unit agotan su tiempo en la imagen nueva de GitHub

## Qué pasaba

La imagen `xcode-27-arm64` 20261216.0451.1 (16-dic) atasca la máquina al correr los unit con el simulador iOS 27.0.
De 10 tandas con registro acabó 1; en la 20261123.0387.2, con el mismo Xcode y el mismo iOS, todas.

## Causa

Medido en una tanda de control: durante el atasco el núcleo del sistema se lleva el 88 % de la CPU (36-46 % en
una tanda sana) y pasan 29 min sin una prueba. No es disco, ni intercambio, ni el runtime desmontándose. Es un
fallo de la imagen: lo reconoce GitHub en https://github.com/actions/runner-images/issues/15374 y recomienda el
simulador 27.2. El porqué dentro de CoreSimulator no se sabe.

## Arreglo

1. En esa imagen los unit van al 27.2 (`SIM_RUNTIMES_ATASCADOS` en `ci-simulador.sh`). Las demás no cambian.
2. Una tanda sin pruebas a los 6 min se corta, dice el motivo y sigue en otro runtime. Nunca da verde sin pruebas.
3. Leer los tiempos por suite tiene tope de 5 min: se comía el job y GitHub borraba el registro.

## Prueba

| Tanda, en la imagen nueva | Simulador | Resultado |
|---|---|---|
| Control | 27.0 | 40 min y cortada, 1.060 pruebas |
| Tanda 2 | 27.2 | verde, 6.572 pruebas, 26 min el job |
| Tanda 1 | 27.2 | verde, 6.313 + 97 pruebas, 24 min el job |
| Tanda 3, forzada al 27.0 | 27.0 → 27.2 | cortada a los 6 min, cambió sola y acabó verde, 6.552 pruebas, 40 min el job |

## Qué queda

Cuando GitHub retire esta imagen, borrar su pareja de `SIM_RUNTIMES_ATASCADOS`. Dejarla no hace daño.
