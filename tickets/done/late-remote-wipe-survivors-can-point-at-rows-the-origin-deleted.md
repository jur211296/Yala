---
id: late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted
status: done
priority: low
area: "sync, settings"
created: 2026-09-28
updated: 2026-12-14
card: tablero-un-gasto-apuntado-sin-red-despues-de-vac-qq6z
source: "review adversarial de `late-remote-wipe-signal-also-wipes-rows-created-after-it` (lentes de sync y de tests, 2026-09-28); inferido leyendo código, NO reproducido"
---

# Una fila posterior al vaciado que apunta a algo de antes se queda sin ello

## El síntoma, en lenguaje de usuario

Vacío los datos en el iPhone. El iPad, sin red, sigue usándose: apunto un gasto en una cuenta que ya existía y le pongo
una etiqueta de antes. Cuando el iPad se entera del vaciado, el gasto se queda, pero sin cuenta o sin etiqueta.

## Lo medido (2026-09-28, leyendo código)

El receptor tardío corta por fecha (`RemoteWipeCutLogic`): se queda lo creado después de la señal y lo que eso usa.
Tres huecos quedan fuera, los tres con filas que mezclan las dos épocas:

- **Etiquetas**: tienen fecha, así que se cortan por fecha y no por uso. Una etiqueta vieja se va aunque la lleve un gasto
  nuevo: la M2M la limpia `.nullify` y el espejo CSV del gasto (`tagIDs`) queda apuntando a una etiqueta borrada.
- **Cuentas y categorías viejas usadas por algo nuevo**: el receptor las conserva, pero el origen ya las borró y ese
  borrado llega después por el espejo; el `.nullify` deja la fila nueva sin cuenta o sin categoría. Es inherente: la
  cuenta dejó de existir en el parque al vaciar.
- **Escritura sobre la superviviente**: al borrar una fila vieja que comparte una cuenta con una nueva, la inversa
  (`Account.transactions`) cambia. Por el lado a-muchos no suele haber campo que exportar, pero no está medido.

Quién crea esas filas: un dispositivo sin red que se sigue usando tras el vaciado, el uso del propio receptor antes de
procesar la señal, y el arranque (`ApplePayDraftService.processPending`, con la cuenta de la tarjeta; ese borrador no
protege lo que usa y vuelve a preguntar).

## Qué hay que decidir

Si «Vaciar datos» tiene que ganar a lo que se hizo sin red después —y entonces esas filas se van o se quedan
huérfanas— o conservarlas con lo que usan, resucitando en el origen esas cuentas y etiquetas.

## Relacionados

- [[late-remote-wipe-signal-also-wipes-rows-created-after-it]]

## Medido en 2.1 (triage 2026-10-08)

- Sin cambios en `RemoteWipeCutLogic` desde el ticket: lo fechado (etiquetas incluidas) se corta por `createdAt`, y lo no fechado por uso (`takesUndated`).
- Decisión pendiente. A) «Vaciar datos» gana y esas filas se quedan huérfanas o se van; B) se conservan con lo que usan y esas cuentas y etiquetas resucitan en el origen. Recomendada: B, porque ante la duda no se pierde lo que la persona apuntó después del vaciado. Con B sigue en `low`.

Triage 2026-10-08: abierto · low → low · `RemoteWipeCutLogic` sigue cortando las etiquetas por fecha y conservando cuentas y categorías por uso, que el origen ya borró; la decisión de producto sigue sin tomar.

## Medido en el lote L22 (2026-12-08)

- `RemoteWipeCutLogic` sin cambios: lo fechado (etiquetas incluidas) se corta por `createdAt`, lo no fechado por uso.
- **Conservar en el receptor la etiqueta vieja que usa un gasto nuevo no arregla nada por sí solo**: el origen ya la borró al
  vaciar, y ese borrado llega por el espejo igual que el de una cuenta. Por eso no se tocó el corte. La opción B del triage
  (resucitar) exige más que el corte: re-crear esas cuentas y etiquetas con identidad nueva y re-apuntar los movimientos que
  las usan antes de que llegue el borrado.

### Opciones para Jürgen
- **A** · «Vaciar datos» gana: esos movimientos se quedan sin cuenta o sin etiqueta (hoy).
- **B (recomendada en el triage)** · Resucitar: el receptor re-crea con identidad nueva la cuenta, la categoría o la etiqueta
  vieja que usa algo apuntado después y re-apunta esos movimientos. En el origen reaparecen esas cuentas y etiquetas.
- **B'** · Variante barata de B: a esos movimientos sin cuenta los recoge el aviso de «Movimientos sin cuenta», que ya existe.

## Decisión de Jürgen (2026-12-08, en el chat del lote L22)

**B**, resucitar: el receptor re-crea con identidad nueva la cuenta, la categoría o la etiqueta vieja que usa algo apuntado después y re-apunta esos movimientos antes de que llegue el borrado. Lote propio.

## Resuelto (2026-12-14, card YAL-5, opción B de Jürgen: resucitar)

- El receptor tardío, en el mismo borrado y antes de ningún `.nullify`, re-crea con identidad nueva la cuenta, categoría,
  subcategoría o etiqueta VIEJA que usa algo que se queda, re-apunta a la copia todo lo que se queda (movimientos,
  borradores, memorias, favoritos, pagos programados, presupuestos con su CSV, líneas del plan, metas, líneas de una
  tarjeta, subcategorías y el apunte de categoría del grupo) y deja que el corte se lleve la vieja
  (`RemoteWipeResurrection`, plan armado en `DataWipeService.rowsToWipe`).
- **Vieja con prueba**: lo sin fecha solo si lo usa también algo que se va (`RemoteWipeCutLogic.resurrectsUndated`); la
  etiqueta por su fecha (`resurrectsTag`), con la copia nacida después de la señal. Las filas de sistema del puente no se
  copian. La principal de una línea de tarjeta resucitada se resucita con ella.
- Residuales: una cuenta vieja sin un solo uso anterior a la señal no se distingue de una nueva y se queda como estaba; y si
  el borrado del origen baja por el espejo ANTES de que este dispositivo procese la señal, ya no hay qué copiar (lo recoge
  el aviso de «Movimientos sin cuenta»).
Pruebas: `YalaTests/VaciarDatosSinRestos/GastoSinCuentaTrasVaciarTests.swift`.
