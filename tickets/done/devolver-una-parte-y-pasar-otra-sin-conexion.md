---
id: devolver-una-parte-y-pasar-otra-sin-conexion
status: done
priority: low
area: "credit-cards, sync"
created: 2026-12-24
updated: 2026-12-24
card: YAL-748
source: "encargo 2026-12-24-saldo-inicial-tarjeta-cuotas-offline (YAL-741)"
---

# Devolver una parte al saldo inicial en un teléfono y pasar otra en el otro puede perder deuda

Con 4.000 de saldo inicial y 1.000 ya en cuotas: un teléfono sin conexión devuelve esos 1.000 al saldo y otro, también sin
conexión, pasa 500 a cuotas. Si el segundo guarda el último, la deuda queda en 3.000 en vez de 4.000. Si guarda el último
el que devolvió, queda bien.

Ya pasaba antes de YAL-741. Lo que lo impide es que una parte devuelta se borra, y al sincronizar no se distingue de una
que la persona borró en Registros, que sí debe bajar la deuda. No se ha visto en uso real: sale de leer el código.

## Propuesta

Que «Devolver al saldo inicial» deje constancia de que la parte volvió, sin un registro a la vista ni campos nuevos.

## Resuelto (2026-12-24, YAL-748)

Devolver una parte cambia la fila del saldo inicial por otra que recuerda que volvió. El detalle, en `grupos-y-saldo-de-tarjeta`.
