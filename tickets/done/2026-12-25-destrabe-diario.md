---
id: 2026-12-25-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-25
updated: 2026-12-25
source: encargo destrabe-diario-2026-12-25 (rutina del destrabe diario de noche, YAL-780)
---

# Destrabe diario del 25-dic: un rojo de compilación

## Qué cambia para quien usa la app

Nada por sí solo. Las guías de la web con su QR siguen su camino a 2.4 con auto-merge.

## Por PR

| PR | Qué es | Qué se hizo | Estado |
|---|---|---|---|
| [#1718](https://github.com/jur211296/Yala/pull/1718) | Guías «Avisos de apps» y «Correos», con QR | Arreglado el error de compilación y subido a su rama, sin rebase | Auto-merge activo, CI en cola |
| [#1695](https://github.com/jur211296/Yala/pull/1695) | Video demo, borrador | Nada: espera un inicio de sesión | Igual |

## La causa no era la expresión larga

El encargo citaba el error de tiempo en la línea 67 de `SubcategorySelectorViewModel.swift`. El log trae antes otro, en la
línea 63: «generic struct `Dictionary` requires that `Category` conform to `Hashable`». El de la 67 es su arrastre. El PR no
tocaba ese fichero: en builds incrementales el compilador pierde a veces la conformidad que da `@Model`.

El selector agrupa ahora por `persistentModelID`, en pasos con tipo explícito. El orden de la lista es el mismo y lo fija una
prueba nueva.

## Evidencia

- En la Mini: `Yala Dev` y `YalaTests` compilan (17 min 41 s en limpio, 26 s en incremental) y 16 casos en verde.
- Los 42 pasos de `coverage-index`, en verde en local.
- No corrido: el scheme `Yala` y las pruebas de interfaz.
- **El fallo no se reprodujo en local.** La Mini lleva Xcode 27.3 y el CI 27.1: quien confirma el arreglo es el CI.

## Encontrado

El mismo patrón, un `Dictionary` con clave `Category`, sigue en `SubcategoryTransferViewModel.swift:83` y en
`ImportIntroSheet.swift:470`. Hoy compilan. Si el CI cae ahí con el mismo mensaje, el arreglo es el mismo.
