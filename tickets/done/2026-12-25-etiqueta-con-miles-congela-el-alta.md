---
id: 2026-12-25-etiqueta-con-miles-congela-el-alta
status: done
priority: low
area: performance
created: 2026-12-25
updated: 2026-12-27
card: YAL-785
source: hallazgo de YAL-120 (guardar en una cuenta con 20.000 sin congelar)
---

# Guardar un movimiento con una etiqueta usada en 20.000 congela la app medio segundo

## Qué le pasa a quien usa Yala

Si le pone a un movimiento nuevo una etiqueta que ya llevan miles, guardar bloquea la pantalla. Sin etiqueta, o con una
poco usada, no.

## Medido (25-dic-2026, simulador iPhone 17 Pro, iOS 27.2, Mini)

20.000 movimientos en disco con la misma etiqueta y ninguno en memoria, cuatro altas: `setTags(from:)` 473–477 ms y
`save()` 58–80 ms. Es la carga de `Tag.transactions`, la misma trampa que YAL-120 quitó de la cuenta y la categoría.

## Por qué quedó fuera

La relación es de muchos a muchos: no hay una columna en el movimiento que escribir sola, y el espejo `tagIDs` y lo que
sube a iCloud dependen de cómo se enlace.

## Hecho cuando

Guardar un movimiento con esa etiqueta no bloquea el hilo principal más de 50 ms, con una prueba que lo mida y la
etiqueta igual en la app, en iCloud y en la nube.

## Resolución (2026-12-27, YAL-785)

Sin tocar el esquema: el movimiento nuevo escribe solo su lado de la relación (`AltaDeMovimiento`). Medido en la Max: guardar
un gasto con esa etiqueta pasa de 509-628 ms a 36-54 (mediana 37-45). También al editar para añadirla. **Quitársela** a un
movimiento guardado sigue tardando ~0,3 s. Detalle: `2026-12-27-lote-guardado-y-tipo-de-cambio.md`.
