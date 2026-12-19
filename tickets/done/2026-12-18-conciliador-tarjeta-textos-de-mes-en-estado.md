---
id: 2026-12-18-conciliador-tarjeta-textos-de-mes-en-estado
status: done
priority: low
area: accounts
created: 2026-12-18
updated: 2026-12-18
source: Encontrado al cerrar la parte 2 del conciliador en tarjetas (card YAL-566), 18-dic-2026.
---
# Conciliador en una tarjeta: dos textos del estado siguen hablando de «mes»

## Qué ve la persona

En una tarjeta con día de corte, el conciliador ya nombra el ciclo en casi todo («Tu ciclo del 21 oct al 20 nov cuadra
con tu banco»). Quedan dos textos de la pantalla de estado (`ConciliadorEstadoView`) que dicen «mes»:

- el vacío: «Puedes registrarlo y empezar el **mes** siguiente cuadrado» (`conciliador.state.empty.body.one/other`);
- el aviso de páginas: «Sin esas páginas, la comparación dejaría fuera parte del **mes**» (`conciliador.state.pages.note`).

## Arreglo propuesto

Como en la parte 2: `ConciliadorTexto.vacioTexto(_:periodo:)` y `paginasNota(_:)` eligen la variante de ciclo de la tabla
`ConciliadorTarjeta.strings` (16 idiomas) cuando `esCiclo(periodo)`, y `ConciliadorEstadoView` les pasa `modelo.mes`.
Esa vista no estaba en el `toca:` de YAL-566.

## Hecho (18-dic-2026)

- En una tarjeta con día de corte, el vacío dice «…empezar el ciclo siguiente cuadrado» y el aviso de páginas «…dejaría
  fuera parte del ciclo». En una cuenta bancaria siguen diciendo «mes».
- Tres claves nuevas en los 16 `ConciliadorTarjeta.strings`; `Localizable.strings` sin tocar.
- Pruebas: `YalaTests/ConciliadorTarjeta/TextosCicloEstado/ConciliadorTextosCicloEstadoTests.swift`.
