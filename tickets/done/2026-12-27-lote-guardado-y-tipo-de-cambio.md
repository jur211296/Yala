---
id: 2026-12-27-lote-guardado-y-tipo-de-cambio
status: done
priority: medium
area: "performance, import, panel"
created: 2026-12-27
updated: 2026-12-27
card: "YAL-785, YAL-775"
source: "Lote del 27-dic-2026 (encargo 2026-12-27-lote-guardado-y-tipo-de-cambio)"
---

# Guardado más ágil, importación segura y pérdida por tipo de cambio

## Qué cambia para quien usa Yala

- **Etiquetas.** Guardar un movimiento con una etiqueta que ya llevan miles no para la pantalla.
- **Compras en cuotas con intereses.** Apuntar los intereses de los cortes ya pasados tampoco, en una tarjeta con miles.
- **Importar.** Si otro dispositivo cambia la cuenta mientras se guarda una importación, su cambio se conserva.
- **Panel (YAL-775).** Pasar soles a la cuenta en dólares cuenta como comprar dólares, al cambio de esa transferencia. La
  tarjeta «Pérdida por tipo de cambio» ya no desaparece.

## Medido (Max, simulador iPhone 17 Pro, iOS 27.2, 20.000 movimientos en disco y ninguno en memoria)

| Qué | Antes | Después |
|---|---|---|
| Guardar un gasto con la etiqueta | 509-628 ms | 36-54 ms (mediana 37-45) |
| Guardar una transferencia con la etiqueta | dos veces lo del gasto (sin medir) | 35-49 ms; la primera del proceso, 104-127 |
| Editar uno para ponerle la etiqueta | ~345 ms (305 de asignarla y 40 de guardar) | 16-23 ms |
| Apuntar 8 intereses de cuotas | 440-456 ms | 32-42 ms |

El «antes» del gasto es la asignación normal más el guardado, en la misma corrida. Se repite con
`TEST_RUNNER_YALA_MEDIR_YAL785=1` y `YalaTests/EtiquetaConMilesTests`. No se midió en un iPhone.

## Cómo funciona

- **Etiquetas e intereses:** `AltaDeMovimiento` escribe solo el lado del movimiento. El historial del almacén (de donde leen
  iCloud y la nube) y lo que sube a la nube salen idénticos a los de antes; se comparan en la prueba. No cambia el esquema.
- **Importación:** enlazar así no marca la cuenta como cambiada, y guardar ya no reescribe su fila. Vale también para la
  categoría, la subcategoría y la etiqueta. Lo que llega antes de guardar sigue repitiendo la pasada.
- **Tipo de cambio:** `FXPnLLogic` busca la pata que salió. Si es de otra moneda, lo que entró costó lo que salió. En la misma
  moneda sigue sin contar, y sin la otra pata no se inventa nada.

## Lo que queda

- **Quitar** una etiqueta con miles de un movimiento guardado sigue tardando ~0,3 s: el camino rápido no llega al disco.
- Al importar, dos filas se siguen escribiendo enteras: el saldo inicial que el archivo adelanta de fecha y la categoría que
  estrena subcategoría. Un cambio ajeno a esas dos durante el guardado (~0,8 s con 10.000 filas) se pisaría.
- **Pasar dólares a soles** sigue sin contar como venta, y la tarjeta desaparece igual que antes en la compra. Leído en el
  código; no estaba en lo decidido.
