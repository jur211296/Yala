---
id: 2026-12-29-destrabe-diario
status: done
priority: medium
area: "ci, web, import"
created: 2026-12-29
updated: 2026-12-29
source: encargo destrabe-diario-2026-12-29 (rutina del destrabe diario de noche; incluye YAL-894)
---

# Destrabe diario del 29-dic: tres rojos reales, uno que se curó solo y 2.4 roto en la web

## Qué cambia para quien usa la app

- En la web, al eliminar una categoría o una etiqueta el botón vuelve a decir «Eliminando…». Desde las 21:55 salía en
  blanco en 2.4 (no llegó a desplegarse desde esta sesión).
- Lo demás no cambia nada por sí solo: deja entrar en 2.4 los PR que esperaban al CI.

## Por PR

| PR | Qué es | Rojo | Qué se hizo |
|---|---|---|---|
| [#1782](https://github.com/jur211296/Yala/pull/1782) | Deshacer importación borra lo ya subido a la nube | No compilaba: `ImportIntroSheet.swift:470`, `Dictionary` con clave `Category` | La plantilla agrupa por `persistentModelID`, como el selector de #1718 |
| [#1767](https://github.com/jur211296/Yala/pull/1767) | Aviso clásico si las Live Activities están apagadas | `ningunTestCreaUnDominioSinApuntarlo` | Una línea: `testDefaults(suiteName:)` |
| [#1770](https://github.com/jur211296/Yala/pull/1770) | Importar y conciliar sin descuadrar ni duplicar | `lote7Accessors_neverReturnTheRawKey`, y chocaba con 2.4 | La prueba distingue una frase de una clave; rebase sobre 2.4 |
| [#1785](https://github.com/jur211296/Yala/pull/1785) | Eliminar y ordenar categorías y etiquetas | Un Mac que no llegó | Nada: el otro Mac hizo su parte y entró en 2.4 a las 21:55 |
| [#1695](https://github.com/jur211296/Yala/pull/1695) | Video demo, borrador | Ninguno | No se tocó |

## Lo que el encargo daba por otra cosa

- **#1770 no era un fallo del runner.** El veredicto no nombra la prueba cuando cae en el Mac ayudante («en el job del
  ayudante»); la anotación de ese job, sí. El aviso en inglés acaba una frase en «category.» y la prueba buscaba ese texto
  para cazar claves de traducción crudas.
- **#1785 no hacía falta relanzarlo.** Un «Unit tests» cancelado sin Mac no es un rojo: el ayudante corre las dos mitades.

## 2.4 roto en la web

#1786 retiró un texto que nadie usaba y #1785, que entró después, lo usa. Cada uno pasaba su CI a solas; juntos fallaban los
tipos de `webapp`. Ese job no es requisito para mergear, así que no frenó a nadie. El texto vuelve en los 14 idiomas.

## Evidencia (Max, Xcode 27.3; el CI usa 27.1)

- #1782: compilan la app, `YalaTests` y `YalaUITests`; 88 pruebas en 17 suites, `ImportarLote1UITests` y la plantilla
  generada en el simulador comparada con los datos: 69 filas de 69, en el mismo orden. **El fallo del compilador no se
  reprodujo en local**: quien confirma el arreglo es el CI.
- #1767: 17 pruebas en 2 suites.
- #1770: rebasado sobre 2.4 con #1785 dentro; 247 pruebas en 38 suites, en inglés como el CI, y las 2569 de la web.
- Web en 2.4 con el arreglo: tipos limpios, 2517 pruebas y la receta de `verify` en verde.
- No corrido: el scheme `Yala` ni la suite completa.

## Encontrado

- La última copia de `Dictionary` con clave `Category` sigue en `SubcategoryTransferViewModel.swift:83` (YAL-900).
- GitHub no daba Macs esta noche: por eso cayeron la nocturna (`52661739267`) y el primer intento de #1782
  (`52666242092`), que ya se relanzó.
