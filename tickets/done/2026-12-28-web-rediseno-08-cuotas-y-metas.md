---
id: 2026-12-28-web-rediseno-08-cuotas-y-metas
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 8 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-808.
---
# App web: Cuotas y Metas

**Qué cambia para quien usa la web.** En Cuotas, lo que pagas y lo que te pagan se ven a la vez, y cada compra, préstamo o venta lleva un tramo por cuota. En Metas, cada meta es una tarjeta con lo que llevas, cuándo llegas, tu ritmo al mes y «Agregar» a un toque.

## Qué quedó hecho

- **Cuotas:** a la izquierda, el total del mes, «Lo que pagas», los préstamos y las terminadas; a la derecha, «Lo que te pagan». Hasta 1.120 px, una columna. Sale el selector Compras/Ventas.
- **Metas:** dos tarjetas por fila; las cumplidas, al final.
- **Detalle:** al costado desde 1.121 px y con ✕; más angosto, en su hoja. Ya no se abre uno solo al entrar.
- **La Gota:** dice qué compra termina antes y cuánto te libera al mes, y celebra la meta que pasa del 80 %. También está en las dos pantallas vacías.
- **Atrasado** va en ámbar, no en rosa.
- Once textos nuevos en los 16 idiomas. No cambian los cálculos ni las acciones.

## Para las piezas que siguen

- **`.reg-split`** de `app.css` ya no la usan Cuotas, Metas ni Registros: antes de quitarla (14), mira quién queda.
- **`app/planes.ts`** decide los tramos y de quién habla la Gota.
- **`cuotas.css` y `metas.css`** guardan reglas de las pestañas de Planificación y Grupos en el celular (`.psegs`).

## Encontrado, sin tocar

- Pasado el corte de la tarjeta, la fila dice «Cuota 2 de 6» y el calendario del detalle marca la 1 como «Este mes»: la fila cuenta el pago abierto de la tarjeta y el calendario, el mes. Ya pasaba antes; lo decide el servidor.
- El ícono de la categoría de cada compra, que dibuja la maqueta, pide que el servidor lo mande.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px, con y sin detalle. Seis idiomas a seis anchos (320 a 1440 px), con montos de siete cifras, nombres largos y 60 cuotas: nada se sale de su tarjeta. En el navegador: abrir y cerrar una venta y una meta, las 24 cuotas de un préstamo, y las hojas de nueva compra, adelantar y agregar (sin guardar). No se probó contra staging ni se desplegó.
