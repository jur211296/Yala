---
id: insertar-en-cuenta-grande-sin-congelar
status: done
priority: low
area: performance
created: 2026-12-03
updated: 2026-12-25
card: YAL-120
source: hallazgo h-1e9ece9850 (cierre de «Nube congelamiento Yala iOS, parte A»), confirmado en el lote C de 2.3.1; card tablero-insertar-un-movimiento-en-una-cuenta-con-gztg
---

# Insertar un movimiento en una cuenta con 20.000 congela la app un cuarto de segundo

## Qué le pasa a quien usa Yala

Con una cuenta de historial muy largo (20.000 movimientos), guardar un movimiento nuevo en ella bloquea la pantalla
unos 0,3 s. Con historiales normales no se nota.

## Medido (3-dic-2026, simulador iPhone 17 Pro, iOS 27.2, Max)

Prueba temporal sobre `CuelguesFixture` (20.000 movimientos en una cuenta, store en disco), cinco altas seguidas:

| Paso | Coste |
|---|---|
| `tx.account = cuenta` (la primera vez) | 2 ms |
| `tx.account = cuenta` (tras cada `save()`) | 0,27 s |
| `context.save()` | 35 ms |

El coste está en que SwiftData reescribe la lista inversa (`Account.transactions`) al asignar la relación; es la misma
trampa que `.claude/rules/swiftdata-cloudkit.md` documenta para el pase de refs colgadas (`DanglerRelationshipBatch`).

## Por qué quedó fuera del lote C

El encargo pedía arreglarlo solo si era chico y seguro, sin tocar dinero ni sincronización. El arreglo cambia cómo se
enlaza el movimiento con su cuenta en todos los caminos de alta, que alimentan saldos y el canal de la nube.

## Hecho cuando

Guardar un movimiento en una cuenta con 20.000 no bloquea el hilo principal más de 50 ms, con una prueba que lo mida.

## Resolución (2026-12-25, YAL-120)

**La causa no era reescribir la lista, era cargarla.** `tx.account = cuenta` hace que SwiftData lea de disco los 20.000
movimientos de `Account.transactions` para añadirle uno. `tx.category` hace lo mismo con la suya, y era la mitad que el
ticket no veía. Pasa cuando los movimientos no están en memoria: abrir el «+» antes de que cargue el Panel, o sin Panel.

El alta escribe ahora solo el lado del movimiento, que es el único con columna (`AltaDeMovimiento`,
`Yala/App/Logic/AltaEnCuentaGrande/`). No cambia el modelo: ni esquema de iCloud ni migración. Lo usan el formulario, la
transferencia, la Bandeja (una a una, en lote, desde su hoja y al liquidar) y los borradores de Yala IA.

Medido en la Mini (simulador iPhone 17 Pro, iOS 27.2, 20.000 movimientos en disco), guardar desde el formulario:

| Movimientos en memoria | Antes | Después |
|---|---|---|
| No (Yala recién abierta) | 460–536 ms | 26–29 ms |
| Sí (el Panel ya cargó) | 57–86 ms | 31–33 ms |

El «después» es de la corrida final, con la Mini tranquila. Con la Mini cargada, lo habitual fue 35–50 ms, con guardados
sueltos de hasta 64 ms, y una de tres corridas dio mediana de 53 ms con todo en memoria. Lo que queda es casi todo el
guardado de SwiftData con las tres relaciones. No se midió en un iPhone.

| Salida probada | Coste del enlace |
|---|---|
| Asignar tras insertar | igual que antes |
| Añadir desde la lista (`append` o entera) | igual o peor |
| Otro `ModelContext` | igual |
| Escribir solo el lado del movimiento | 0 ms (elegida) |

## Paso 0

- La categoría y la subcategoría van también: cuestan lo mismo que la cuenta.
- Solo altas. Una edición, o un dueño sin guardar, sigue por la asignación normal.
- El gasto de grupo queda fuera: llama al puente antes de guardar, y hasta el guardado la lista no trae el movimiento.
- La pista de moneda de Apple Pay se recalcula una vuelta después de guardar (~10 ms menos en el guardado).

## Queda fuera

Con una **etiqueta** usada en miles de movimientos, cada alta carga la suya:
`tickets/backlog/2026-12-25-etiqueta-con-miles-congela-el-alta.md`.

Los intereses de una compra en cuotas con cortes ya pasados (`InteresCuotasService`) se crean después de guardar y por la
asignación normal: esa alta sigue cargando la lista de la tarjeta. Sin medir.
