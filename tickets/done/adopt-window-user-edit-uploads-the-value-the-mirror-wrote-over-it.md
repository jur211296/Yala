---
id: adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it
status: done
priority: low
area: "modo-nube, migración"
created: 2026-09-26
updated: 2026-12-08
card: tablero-al-entrar-en-tu-cuenta-de-la-nube-un-imp-7f16
source: "review adversarial (lente de consumidores) de `adopt-window-late-imports-overwrite-newer-cloud-edits`, 2026-09-26"
---

# En la ventana del adopt, una edición mía que el espejo pisa después sube con el valor del espejo

## El problema, en lenguaje de usuario

Activo la nube en mi segundo iPhone. Antes de cerrar y volver a abrir la app, cambio el importe de un gasto a 9,00. Justo
después, iCloud termina de bajar una versión vieja de ese gasto con 4,00. Al reabrir, lo que sube a la nube es 4,00.

## Lo medido (2026-09-26, en el código) e inferido

- Medido: el drain construye cada cambio desde la fila VIVA (`CloudSyncEngine.appendUpsert(model:)`), no desde el valor de
  la transacción. El primer drain tras el remonte lee las dos transacciones a la vez: la del usuario (se traduce) y la del
  espejo (desde `adopt-window-late-imports-overwrite-newer-cloud-edits` no se traduce si la fila la conoce el backend).
- Medido: la del usuario emite solo las columnas que tocó, con el valor que dejó el espejo y un HLC fresco.
- Inferido, sin reproducir: que el orden «edición local y después import del espejo sobre la misma fila» pase en la práctica;
  exige editar justo esa fila en la ventana entre el paso 3 del adopt y el relanzamiento.

## Opciones, sin decidir

- Si en la misma vuelta del drain el espejo cambió después esa fila conocida, no traducir tampoco la edición local (manda
  el backend; la edición del usuario se pierde).
- O leer el valor de la columna en la transacción del usuario en vez de la fila viva (el History de SwiftData no lo expone
  hoy: habría que medirlo).

## Relación

- Surge de `adopt-window-late-imports-overwrite-newer-cloud-edits` (regla «Y lo que el espejo importa TARDE…», punto 4).

## Medido en 2.1 (triage 2026-10-08)

- `CloudSyncEngine.appendUpsert(model:…)` sigue construyendo el delta con `DeltaEmitter.emit(model:)` sobre la fila viva, no con el valor de la transacción.
- `skipsAdoptBackendKnownRow` solo salta los cambios con autor del espejo (`requiresMirrorAuthor`); la edición del usuario sobre la misma fila sigue saliendo, con el valor que dejó el espejo.

Triage 2026-10-08: abierto · low → low · el drain sigue leyendo la fila viva y solo salta lo del espejo; exige editar justo esa fila entre el paso 3 del adopt y el relanzamiento.

## Resuelto (lote L23, 2026-12-08)

**Qué cambia para la persona.** Si cambia un importe en la ventana del adopt y después iCloud baja encima la versión vieja,
al reabrir ya no se sube esa versión vieja con hora nueva: manda la nube, y el primer pull trae su versión.

**Arreglo.** `CloudSyncEngine`: el drain arma, en la ventana del adopt, la última transacción del espejo de la vuelta que tocó
cada fila (`adoptWindowLastMirrorTouch`). Una edición local de una fila que el backend conoce y que el espejo pisa DESPUÉS en
la misma vuelta tampoco se traduce, pero solo si el espejo vuelve a escribir ALGUNO de los atributos que la edición cambió,
o inserta la fila (`mirrorOverwritesLater`). Si el espejo toca otro campo, la edición sube (review del lote). Opción 1 del ticket; la 2 (leer el valor de
la transacción) no la expone el History.

**Prueba.** `MigrationWorkExecutorTests.adoptLateImport_localEditOverwrittenByTheMirrorLaterDoesNotUpload` (junto a su
andamio del adopt, que es privado de esa suite): la fila pisada no sube; control en la misma escena, la editada que nadie pisó
sí, y la que el espejo solo pisó en otro campo, también. Mutante: con `overwrittenLater = false`, la fila pisada vuelve a
subir.
