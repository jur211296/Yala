---
id: 2026-12-30-devoluciones-e-ingreso-web
status: done
priority: high
area: "web"
created: 2026-12-30
updated: 2027-01-01
source: Piezas de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Marcar devoluciones de gastos desde un ingreso en la web

Sesión 13 de 15 de la cadena de devoluciones (YAL-930).

## Qué cambia para quien usa Yala web

- Al crear o editar un ingreso, y al revisar uno de la Bandeja, hay un botón grande: «Devolución de un gasto registrado».
- Abre un buscador con todos los gastos: nombre, nota o monto, y filtros que se combinan (período, cuenta, categoría, necesidad, monto y moneda).
- Arriba salen hasta 3 gastos recientes que podrían ser. Ninguno viene elegido.
- Al elegir uno se ve «Devolución de gasto • Cena con amigos», cómo queda tu parte y un aviso si te devolvieron de más.
- Nada se guarda hasta tocar Guardar. Quitar el gasto de una devolución ya guardada la deja en «Reembolsos».

## Resolución

- El buscador es `webapp/src/client/app/apuntar/ElegirGasto.tsx`; la búsqueda y los filtros, `gastosParaElegir.ts`.
- El servidor entrega los gastos con `/api/registros?para=devolucion`. Solo van los que después acepta al guardar.
- El botón no sale en favoritos, pagos planificados, edición de varios ni en un registro enviado desde la web que aún está en la Bandeja.
- En la Bandeja, el gasto elegido se recuerda mientras la página está abierta; «Guardar los listos» no une nada.
- No funciona hasta desplegar, en este orden: `devoluciones_2_4` → gateway → `web9_35` → web. Antes, guardar con un gasto contesta que no está activado.
- Pruebas: `webapp/test/devoluciones-e-ingreso-web/`.
