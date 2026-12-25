---
id: saldo-inicial-tarjeta-cuotas-offline
status: done
priority: medium
area: "credit-cards, sync"
created: 2026-12-23
updated: 2026-12-24
source: "encargo 2026-12-23-dinero-2-grupos-ventas-tarjetas-panel (YAL-730), hallazgo h-0311306c60; antes `dos-telefonos-reparten-el-mismo-saldo-inicial-de-tarjeta`"
card: YAL-741
---

# Dos teléfonos sin conexión pasan a cuotas partes del mismo saldo inicial y la deuda crece

Con 4.000 de saldo inicial, si un teléfono sin conexión pasaba 1.000 a cuotas y otro 500, al sincronizar la deuda quedaba
en 5.000 o 4.500, según quién guardaba el último. Cada teléfono guardaba «lo que queda» y solo sobrevivía uno de los dos.

## Qué cambia

- Al sincronizar quedan 2.500 al contado y 1.500 en cuotas: la deuda sigue siendo 4.000, gane el teléfono que gane.
- Se corrige solo cuando llegan los cambios con la app abierta, al abrirla o volver a ella, y al abrir «Pasar a cuotas una
  parte». Hasta que uno de los teléfonos lo hace, la web enseña la cifra vieja.

## Cómo se guarda

El importe del saldo inicial sigue siendo lo que queda, porque lo suman la app, la web, los widgets y las versiones
anteriores. A su lado, en `metaRef` (ya existe en iCloud de producción y en la nube, sin esquema nuevo), va qué partes tiene
ya descontadas y por cuánto; cada parte dice cuánto salió. Todo lo que se debía es siempre lo que queda más lo descontado,
así que cualquier guardado que gane basta para completar el otro (`SaldoInicialEnCuotasLogic.pendiente`).

## Saldos ya guardados

Ya cuadran y no se tocan al actualizar. Se anotan la primera vez que se cambian sus cuotas, con las partes de antes
incluidas. No hay conversión en bloque: en un teléfono a medio descargar fijaría una deuda equivocada. Un saldo que ya se
descuadró antes de este arreglo no se puede reconocer: se corrige editando el saldo de la tarjeta.

## Lo que no cubre

Los dos primeros se resolvieron el mismo día en `grupos-y-saldo-de-tarjeta` (YAL-748).

- Un teléfono devuelve una parte entera al saldo inicial y otro, sin conexión, pasa otra: si el segundo guarda el último, la
  parte devuelta se pierde de la deuda. Ya pasaba, y no se distingue de borrar la parte en Registros.
- Editar el saldo inicial de la cuenta en un teléfono mientras otro, sin conexión, pasa una parte.
- Dos teléfonos con una versión anterior a este arreglo.

## Pruebas

`YalaTests/SaldoInicialTarjetaCuotasOffline`: dos teléfonos, un solo teléfono y saldos guardados con el formato anterior.
