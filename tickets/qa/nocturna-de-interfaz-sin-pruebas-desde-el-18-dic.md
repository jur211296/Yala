---
id: nocturna-de-interfaz-sin-pruebas-desde-el-18-dic
status: qa
priority: high
area: "ci, qa, pruebas de interfaz"
created: 2026-12-22
updated: 2026-12-23
card: YAL-713
source: YAL-700
---

# La nocturna no prueba la interfaz desde el 18-dic

## Qué pasa

La nocturna es la única que corre todas las pruebas de interfaz. Desde el 18-dic casi no corre ninguna:

| Nocturna | Imagen del runner | Casos de interfaz corridos |
|---|---|---|
| 5 al 16-dic | 20261123.0387.2 | entre 884 y 1.401 |
| 17-dic | mitad y mitad | 733 |
| 18-dic | 20261216.0451.1 | 99 |
| 19-dic | 20261216.0451.1 | 0 |
| 20-dic | 20261216.0451.1 | 0 |
| 21-dic | 20261216.0451.1 | 6 |
| 22-dic | 20261216.0451.1 | 0 |
| 23-dic | 20261216.0451.1 | 1 (y 8 de las 14 tandas sin máquina) |

Contado en los registros de las tandas (`Test Case … passed|failed`); los registros de las tandas canceladas no se
pueden leer.

## Causa probable

La imagen nueva de GitHub atasca la máquina con el simulador iOS 27.0
(https://github.com/actions/runner-images/issues/15374). Las pruebas unitarias ya esquivan el problema pasando al 27.2
(`tickets/done/2026-12-17-ci-imagen-nueva-sin-tiempo.md`); la interfaz no puede, porque con el Xcode 27.1 del CI su
paquete no carga en el 27.2. `.claude/rules/ci-qa.md` dice que en esa imagen la interfaz «casi siempre corre»: estos
datos lo desmienten.

## Qué hay que hacer

1. Mirar si ya hay una imagen nueva que no se atasque.
2. Si no, valorar compilar la nocturna de interfaz con el Xcode 27.2, para poder usar el simulador 27.2.
3. Corregir la frase de `ci-qa.md`.

## Hecho cuando

Una nocturna vuelve a correr las 14 tandas de interfaz con más de 1.300 casos.

## Estado (23-dic)

Arreglo puesto: la interfaz va con Xcode 27.2 e iOS 27.2 (`tickets/done/nocturna-interfaz-vuelve-a-correr.md`). Pasa a
`done` cuando una nocturna corra las 14 tandas con más de 1.300 casos. Si faltan tandas, mira antes si fue por falta
de máquina («was not acquired by Runner»): eso no es de este ticket.
