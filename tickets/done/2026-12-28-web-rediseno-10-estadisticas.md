---
id: 2026-12-28-web-rediseno-10-estadisticas
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 10 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-810.
---
# App web: Estadísticas en tres vistas

**Qué cambia para quien usa la web.** Resumen dice qué decidir hoy; Tendencias enseña cómo va el mes contra el anterior y qué días se gastó; Distribución enseña a dónde va el dinero, por categoría, subcategoría, comercio o cuenta.

## Qué quedó hecho

- **Resumen:** cuatro cifras (te queda, promedio diario, mayor gasto y suscripciones), «Para decidir hoy» con el presupuesto que se pasó y los pagos pendientes, dónde gastaste más, salud financiera y gastos hormiga.
- **Tendencias:** saldo, entradas o salidas contra el mes anterior; entradas y salidas de seis meses, por cuenta o por moneda; calendario de gasto (tocar un día abre sus registros); día de la semana, y necesidades por mes.
- **Distribución:** el recorrido del dinero, con o sin subcategorías; la lista por categoría, subcategoría, comercio o cuenta; necesidad, etiquetas y un comentario de la Gota sobre lo que más pesa.
- **Colores:** turquesa si entra o mejora, índigo si sale, ámbar si subió o se pasó, siempre con flecha. La salud financiera deja el rosa.
- **Cuenta sin movimientos:** una sola pantalla con la Gota y «Nuevo registro».
- **Servidor, solo campos nuevos** en `/api/estadisticas`: `comercios`, `cuentas` y `necesidades_mes`. Los cálculos de antes no cambian.
- Textos nuevos en los 16 idiomas.

## Para las piezas que siguen

- **Reportes (11):** sigue con `Variacion` (▲▼ y rosa); la nueva es `Cambio`, en `estadisticas/Distribucion.tsx`. Al rediseñarlo, quita `Variacion`.
- **`estadisticas/LineaContra.tsx`** es la línea «este mes contra el anterior»; la usan el Panel y Tendencias.
- **`estadisticas/Piezas.tsx`** trae `Tarjeta` y `Chips`.

## Encontrado, sin tocar

- La nota de salud no se entera de «Solo gastos»: `tickets/backlog/2026-12-28-web-salud-financiera-ignora-solo-gastos.md`.
- «Gasto por día de la semana» puede diferir un céntimo del total, porque suma días ya redondeados. Ya pasaba antes.
- `/api/estadisticas/flujo` se queda sin pantalla que lo use. Con él salen del dibujo los pagos planificados, que la maqueta no trae.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px; alemán a 1121 y 320 px; montos ocultos, «Solo gastos» y cuenta sin movimientos. En el navegador: detalle de una categoría, salud, un día del calendario, «Ver compras», un comercio, una cuenta y el presupuesto; los importes cuadran con Registros. Grupos, Cuentas y Reportes salen idénticos, y el Panel solo cambia el tono del anillo de salud. No se probó contra staging ni se desplegó.
