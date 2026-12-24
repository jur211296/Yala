---
id: nocturna-interfaz-vuelve-a-correr
status: done
priority: high
area: "ci, qa, pruebas de interfaz"
created: 2026-12-23
updated: 2026-12-23
card: YAL-713
source: encargo 2026-12-23-nocturna-interfaz-vuelve-a-correr
---

# La nocturna vuelve a probar la interfaz, y por qué se cancelan trabajos sin máquina

## Qué cambia para quien usa la app

Nada a la vista. La red que prueba todas las pantallas cada noche, casi parada desde el 18-dic, vuelve a tener un
simulador que funciona.

## 1. La nocturna de interfaz

**Causa.** La imagen de GitHub del 16-dic (20261216.0451.1) atasca la máquina con el simulador iOS 27.0
([15374](https://github.com/actions/runner-images/issues/15374),
[15553](https://github.com/actions/runner-images/issues/15553)). Al 23-dic no hay otra más nueva. Anoche (corrida
51237086403) las tandas 1, 3 y 14 agotaron sus 110 min con 0 o 1 casos; 8 de las 14 ni siquiera recibieron máquina.

La corrida `schedule` de las 03:51 no «saltó» por error: es el respaldo, y no corre si el vigilante ya lanzó la del día.

**Arreglo.** Los trabajos `ui-build` y `ui` usan Xcode 27.2 (27B52), que ya viene en la imagen, y con él el simulador
iOS 27.2. Los unit siguen en 27.1: frenan los PR y su compilador cambia con la release.

**Prueba.** el 23-dic, en una rama desechable (corrida 51431604050): el build compila en verde con Xcode 27.2, en
42 min. La tanda 5 hizo 86 ejecuciones de 81 casos distintos (79 en verde); anoche, las tandas con registro
corrieron 0 o 1. Los 76 casos comparables tardaron 102 min, contra 117 en las noches sanas del 11 al 15-dic: el
atasco no está. La tanda agotó sus 110 min con 81 de sus 119 casos, algo que ya pasaba antes
(`nocturna-interfaz-no-cabe-en-14-tandas`). La tanda 4 no consiguió máquina en 7 intentos.

Rojos de la tanda 5: dos fijos, ya apuntados (`uitest-switching-budgets-and-groups-below-the-mascot`), y uno que pasó
al repetirse (`test_groupOpensBesideTheList…`).

**De paso.** El tope del build sube de 50 a 65 min (el trabajo, de 75 a 95): en 16 corridas tardó hasta 45,5 min, y si se
corta, esa noche no corre ninguna tanda.

## 2. Trabajos de PR que GitHub cancela sin darles máquina (propuesta, sin aplicar)

Medido con la API sobre los trabajos `xcode-27` del 8 al 23-dic (15:35 de Lima), sin contar dos veces los que un relanzamiento copia:

| Qué | 8 al 21-dic | 22 y 23-dic |
|---|---|---|
| Corridas de PR con algún trabajo sin máquina | 41 de 218 (19 %) | 37 de 44 (84 %) |
| Trabajos sin máquina, primer intento | 55 de 786 (7 %) | 50 de 109 (46 %) |
| Trabajos sin máquina, segundo intento | 25 de 106 (24 %) | 39 de 75 (52 %) |

**Causa: GitHub no tiene máquinas `xcode-27` libres para darnos.** No es nuestra cola:

- Los 215 llevan el mismo motivo: «The job was not acquired by Runner of type hosted even after multiple attempts».
- Nunca hubo más de 5 Mac nuestros a la vez, que es el tope de la cuenta. De los 105 de PR y de push desde el 22-dic,
  95 se cancelaron sin que en sus últimos 15 min llegáramos a esos 5; en 19 no teníamos ninguno en marcha.
- 55 de esos 105 se cancelaron a los 15 min justos de nacer: ese parece ser el plazo de GitHub (inferido).
- Ningún trabajo de Linux cayó por esto. La página de estado de GitHub no anuncia ningún incidente de máquinas Mac.
- El porqué dentro de GitHub no se sabe. Coincide con los atascos de la imagen del 16-dic, que alargan los trabajos de
  todos (hipótesis, sin probar).

**Qué frena hoy.** A las 15:40 de Lima, 10 de los 11 PR abiertos con auto-merge estaban en rojo solo por esto, ninguno
por su código. El relanzado automático ya existe, pero actúa una sola vez y enseguida, y el segundo intento cae igual.

### Opciones

La estimación supone que cada intento falla el 48 % de las veces (89 de 184) y que un PR necesita 4 trabajos. Con dos
intentos da 35 %; lo medido fue 13 de 44 corridas (30 %).

| Opción | PR que pasan solos (estimado) | Costo | Contra |
|---|---|---|---|
| **A. Hasta 6 intentos automáticos, también en la nocturna** (recomendada) | 95 % | 0 USD, una sesión corta | Un PR puede tardar 1-2 h más; los intentos seguidos fallan juntos, así que será algo menos |
| B. Menos trabajos por PR: de 4 a 2 | 59 % con 2 intentos | 0 USD, una sesión | Cada PR tarda más, y sola no alcanza |
| C. Máquinas de pago (`xcode-27-xlarge`, 0,102 USD/min) | Casi todos (sin medir) | ~157 USD al día solo en PR (1.540 min al día), más el plan Team | Pide pasar el repo a una organización |
| D. Un Mac propio como máquina del CI | Todos mientras esté libre | 0 USD | Repo público: un PR ajeno correría código en ese Mac; y compite con las sesiones |
| E. No tocar nada | 35 % | 0 USD | Los PR esperan al destrabe de cada noche |

**Recomendación: A.** Ya tiene card (YAL-720, `ci-relanzado-automatico-mas-de-un-intento`), que pide 3 intentos: con 3
pasaría el 63 %, así que conviene subirla a 6 o más: la tanda 5 de la prueba consiguió máquina en el intento 7, tras 1 h 38 min. Un trabajo que
no arranca no gasta minutos. Además, escribir a GitHub
con estas cifras no cuesta nada.

## Qué queda

- **Siguiente comprobación:** la primera nocturna con este cambio en `2.4` (el vigilante la lanza desde las 21:17 de
  Lima). Tiene que correr las 14 tandas con más de 1.300 casos (las sanas daban de 1.225 a 1.361). Puede quedar corta solo por falta de máquinas: el
  relanzado automático no mira la nocturna, y la opción A lo cubre.
- `ci-ui-conteo.sh` deja en verde una tanda que agota su tope y no deja un resultado legible (tanda 3 de anoche: 0 casos
  y trabajo en verde). No se tocó.
