---
id: maquetas-posicion-mascota-flotante
status: done
priority: medium
area: ui
created: 2026-12-25
updated: 2026-12-25
card: YAL-771
source: encargo 2026-12-25-maquetas-posicion-mascota-flotante
---
# Maquetas: dónde va la mascota que flota encima del «+»

**Falta que Jürgen elija; no se cambió nada en la app.** Recomendación: la **C**, en la barra de arriba.
Artifact: https://claude.ai/artifact/4v9w1jP5z7nhCVN928Gjsx

El problema sigue en `origin/2.4` (`65446bf3d`): al abrir, la mascota tapa algo en 5 de los 7 casos mirados.

| Posición | Panel SE | Registros SE | Compartido SE | Compartido Pro Max, portugués, XXL |
|---|---|---|---|---|
| Hoy, encima del «+» | Nota de salud; con XXL, una cuenta | Un importe, con las dos letras | Solo roza | Botón «Ver grupos» |
| A, al lado del «+» | Nada; con XXL, pegada al texto | Borde de una etiqueta; con XXL, el comienzo de un importe | Solo roza | Nada |
| B, esquina izquierda | Título «Tendencias»; con XXL, la otra mascota | Icono de la categoría | Icono; con XXL, solo roza | Icono del grupo |
| **C, barra de arriba** | Nada | Nada | Nada | Nada |

- **Medido:** 56 capturas (claro y oscuro, letra normal y XXL en el SE), pantalla recién abierta. Tocar la mascota abre Yala IA en las
  tres posiciones, en Panel, Registros y Compartido; el «+» no comparte zona de toque con ella.
- El «+» sigue tapando por sí solo lo que tenga debajo, en todas.
- **Descartadas:** más chica (36 pt), que sigue tapando; y apartarse al desplazar, sin montar: no ayuda en la pantalla recién abierta.

## Si se elige la C

- Falta Estadísticas, que también lleva el «+» con la mascota, y probar el iPad y la barra vertical del Duo.
- El margen del final de cada página (`compactFabClearance`) baja 64 pt: ya no hay que reservar sitio para la mascota. Igual con A y B.
- La maqueta mide 44 pt y no lleva candado para quien no tiene Pro: hay que resolverlo.

## Archivos (Max)

`~/Claude/entregas/2026-12-25-maquetas-posicion-mascota-flotante/`: `evidencia/` (capturas) y `maqueta-posiciones.patch`
(las variantes por argumento `-zzGota`; no es código para subir). El parche quita además de la semilla la transferencia del 10 y del 25:
con ella no sale la tarjeta «Pérdida por tipo de cambio» del Panel.

## Encontrado

- La tarjeta de tipo de cambio desaparece si parte de los dólares entró por una transferencia desde una cuenta en soles:
  `FXPnLLogic.summary` salta las transferencias, los lotes no cubren el saldo y `costBasis` devuelve `nil`. Visto con la semilla `minimal`
  el día 25; no se comprobó con datos reales.
