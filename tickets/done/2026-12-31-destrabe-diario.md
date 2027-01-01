---
id: 2026-12-31-destrabe-diario
status: done
priority: medium
area: "ci, groups, tests"
created: 2026-12-31
updated: 2026-12-31
source: encargo destrabe-diario-2026-12-31 (rutina del destrabe diario de noche, YAL-956)
---

# Destrabe diario del 31-dic: un rojo intermitente, con su causa ya arreglada en 2.4

## Qué cambia para quien usa la app

En un grupo sin «simplificar deudas», las filas de quién debe a quién salen siempre en el mismo orden (lo trae #1849). Los importes no cambian.

## Por PR

| PR | Qué es | Rojo | Qué se hizo |
|---|---|---|---|
| [#1846](https://github.com/jur211296/Yala/pull/1846) | El iPhone guarda qué devoluciones son de qué gasto | `siLlegaUnPagoPorConfirmar_noApuntaNada`, intermitente y ajeno al PR | Nada: entró en 2.4 a las 21:12 dentro de [#1848](https://github.com/jur211296/Yala/pull/1848), que llevaba sus commits y tenía el CI en verde |

## La causa del rojo

`GroupBalanceService.consolidateDebts` devolvía las deudas en el orden de un `Dictionary`, que cambia en cada lanzamiento. El arreglo
entró en 2.4 mientras corría este destrabe, dentro de [#1849](https://github.com/jur211296/Yala/pull/1849) (son las líneas de #1844):
las ordena por quien debe, a quién y moneda. Este destrabe había escrito el mismo arreglo con la moneda primero y lo retiró: cambiar
el criterio chocaría con #1844 y no mejora nada para la persona.

Lo que faltaba era una prueba que lo fijara: `YalaTests/DestrabeDiario20261231/OrdenDeLasDeudasDeGrupoTests`. Es lo único que lleva el
PR de este destrabe (YAL-956).

## No se tocaron

#1844, #1832, #1828, #1823 y #1798 (conflictos con su propia sesión en cola) y #1695 (borrador que espera un inicio de sesión).
