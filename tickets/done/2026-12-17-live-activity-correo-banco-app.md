---
id: 2026-12-17-live-activity-correo-banco-app
status: done
priority: high
area: inbox
created: 2026-12-17
updated: 2026-12-17
source: Encargo encargos/lanzados/2026-12-17-live-activity-correo-banco-app.md (card YAL-561), pedido de Jürgen. Parte 1 (servidor) en el PR 1558.
---
# El gasto del correo del banco se aprueba desde la pantalla bloqueada

Cuando el correo del banco deja un gasto en la Bandeja, la persona ve una tarjeta como la de Apple Pay y lo guarda sin
abrir Yala. Si no la toca, a los minutos llega el aviso, que al mantenerlo pulsado también deja aprobarlo.

## Criterio

- La tarjeta enseña monto, comercio, cuenta y categoría, en la pantalla bloqueada y en la isla.
- «Guardar» deja el gasto aprobado, también con Yala cerrada.
- El aviso, mantenido pulsado, enseña la ficha con Aprobar.
- Sin Live Activities permitidas, todo sigue como hoy.

## Qué se hizo (2026-12-17)

- **La tarjeta**: el servidor la abre con un push (`TarjetaBancoCorreoAtributos`); reusa la vista de Apple Pay, en la
  pantalla bloqueada y en la isla. Yala registra su permiso de inicio con los textos ya traducidos al idioma de la app
  (también la moneda principal, para que la isla enseñe «25.90» sin código) y lo renueva si cambian idioma, mascota o
  token, o cada 7 días. Cada tarjeta abierta le pasa su token al servidor.
- **«Guardar»**: trae el gasto si aún no llegó y lo aprueba con la cuenta y la categoría sugeridas. Con Yala cerrada
  queda pedido 7 días y se cumple al abrirla. La tarjeta enseña «Guardado» 2 minutos; si falta algo, «Elige en Yala»
  y el botón abre Yala. Avisa al servidor que la tarjeta se usó.
- **El aviso con pulsación larga**: categoría nueva `yala.avisos24.correoBanco` (Aprobar con Face ID y «Cambiar en
  Yala»). La extensión arma la ficha con el aviso y las cuentas y categorías que Yala apunta al ir a segundo plano;
  «Aprobar» usa la cola del pago automático. Sin ficha (cuenta que no casa, ingreso), el aviso de siempre.
- Textos nuevos en los 16 idiomas.
- Pruebas: `YalaTests/LiveActivityCorreoBanco/` (contrato, plantilla, Guardar con y sin almacén, ficha con y sin datos,
  categoría registrada). 185 + 493 casos de las áreas tocadas en verde.

Capturas (tarjeta e isla, claro y oscuro, completo · sin categoría · guardado): `capturas/2026-12-17-live-activity-correo-banco-app/`.
Antes no existía tarjeta: el gasto del correo solo llegaba como aviso.

## Guion de device-QA (con la Parte 1 desplegada)

1. iPhone 14 con Yala Dev, sesión de test@yala-app.pe y el correo del banco conectado en staging.
2. Reenvía un correo de gasto de prueba. Debe salir la tarjeta con monto, comercio, cuenta y categoría; con el teléfono
   desbloqueado, el monto en la isla.
3. Toca «Guardar» con Yala cerrada: la tarjeta dice «Guardado» y, al abrir Yala, el gasto está aprobado (no en la Bandeja).
4. Otro gasto: no toques la tarjeta. A los 5 minutos llega el aviso; mantenlo pulsado: ficha con chips y «Aprobar».
   «Aprobar» pide Face ID y guarda.
5. Ajustes de iOS › Yala Dev › Actividades en vivo apagado: llega solo el aviso, como hoy.
6. Borra los gastos «PRUEBA-…» que hayas creado.

## Nota para Dan

La app ya habla con `/mail/liveactivity/inicio-token`, `/actividad-token` y `/usada` (Parte 1, PR 1558). Hasta que
esa parte esté desplegada y la bandera encendida, la app registra el permiso pero no llega ninguna tarjeta.

## Decidido sin consultar

- El enlace de «Guardar» se reescribe al esquema de la build (`yala-dev://` en Yala Dev).
- Con Yala abierta, «Guardar» trae la cola y espera como mucho 6 s al ciclo; con Yala cerrada, el pedido dura 7 días y
  la tarjeta solo dice «Guardado» si traía cuenta y categoría.
- El aviso de «usada» es de una sola vez, sin reintento.
- La ficha del aviso casa la cuenta y la categoría por nombre, y solo si el nombre es único; sin cuenta no hay ficha. Sin
  categoría sugerida, la ficha sale con los chips y sin elegida. Los ingresos no llevan ficha. Sin «Recordar en 1 hora».
- Cerrar sesión borra lo de la tarjeta en el App Group; el permiso del servidor caduca solo (no hay ruta para borrarlo).
- La extensión de widgets no recibe textos nuevos: llegan traducidos en la plantilla.
- El ticket va a `done` (lo pide el encargo) con el guion de device-QA aquí, porque no se puede probar hasta que Dan
  despliegue la Parte 1.
- El aviso con pulsación larga no se capturó en el simulador: el modo de prueba de Yala Dev no pide permiso de
  notificaciones y `simctl push` sin él no llega. La ficha la fijan las pruebas; el resto, el guion.
- El revisor del gate vio que el monto corto de la isla lo formatea el servidor en en-US fijo (en Alemania o España sale
  «1,255» donde Apple Pay dice «1.255»). El arreglo es del servidor y la Parte 2 no tocaba el gateway: queda en
  `tickets/backlog/2026-12-17-isla-correo-monto-corto-sigue-region.md`.
