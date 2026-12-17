---
id: 2026-12-14-bandeja-aviso-abre-la-bandeja
status: done
priority: medium
area: bandeja
created: 2026-12-14
updated: 2026-12-15
source: Linear YAL-364 (https://linear.app/yala-pe/issue/YAL-364)
---
# Tocar el aviso de algo en la Bandeja abre la Bandeja, no el registro suelto

Pedido de Jürgen (10-dic-2026): tocar la notificación del banco (`inbox/mail/<id>`) o la del pago automático
(`inbox/draft/<clave>`) abría la hoja del registro suelto, y desde ahí no se puede unir a otro que es el mismo gasto.
Debe abrir la Bandeja con esa fila a la vista.

## Cómo se sabe que está bien

Al tocar la notificación se abre la Bandeja en Pendientes, la lista baja hasta la fila del registro y la resalta unos
segundos; con prueba.

## Cierre (2026-12-15)

- La Bandeja recibe la petición (`BandejaFilaALaVista`), baja hasta la fila que enseña ese borrador (la suya o la
  tarjeta de pareja / «¿Es tu pago?» que lo lleva) y la resalta 4 s con un contorno del acento. Sin animar con
  «Reducir movimiento»; VoiceOver pone el foco en la fila.
- La búsqueda «Buscando el movimiento del banco…» no cambia: cuando el movimiento llega, la fila se resalta y no se
  abre. Si el registro ya no está pendiente, queda la Bandeja sin resaltar. La petición caduca a los 10 s.
- Los botones «Aprobar» y «Recordar» del aviso y los demás usos de `openDraftAfterDelay` no cambian. Tocar un aviso
  del chip Avisos, dentro de la Bandeja, sigue abriendo el borrador.
- Pruebas: `YalaTests/BandejaAbreDesdeAviso/` (lógica, caducidad y cableado) y las tres de interfaz ajustadas
  (`BandejaDesdeNotificacionUITests`, `AvisoBancoPushUITests`, `Avisos24UITests`).
- Device-QA (no bloquea): tocar una notificación real del banco en el iPhone 14 y ver la fila resaltada; lo mismo con
  VoiceOver encendido, comprobando que el foco cae en la fila.
