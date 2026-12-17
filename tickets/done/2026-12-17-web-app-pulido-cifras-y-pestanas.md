---
id: 2026-12-17-web-app-pulido-cifras-y-pestanas
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
source: encargo 2026-12-17-web-app-pulido-cifras-y-pestanas (lote de pulido 1 de 8 de la auditoría de Yala web, YAL-558)
---
# Yala web: las cifras que contradicen a tu app y las pestañas en blanco

Lote de pulido 1 de `docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md`. Frena producción.

## Qué se pide

- Pestañas de Estadísticas: a 360, 390 y 480 px se distinguen las tres.
- «Saldo» en Tendencias y en el Panel: el saldo de las cuentas, hasta «Tu saldo hoy».
- Hoja de Salud: lo pagado se busca en el mes; «hoy tienes» es el dinero de hoy; sin punto doble.
- Comparativa por necesidad: la puesta a mano manda.

## Decidido sin consultar (Paso 0, modo semi)

1. El saldo solo atiende al filtro de cuentas, como la app (decisión del 22-oct): es lo que hay en ellas, no lo que gastaste en algo.
2. Cada punto vale lo que había al cerrar ese día, mes o año, con la tasa de ese día; el de hoy, con la de hoy. Sin signo «+» ni verde.
3. El neto del período no se pinta con otro nombre en la tarjeta: ya está en Resumen y en la lista de tramos. En el código pasa a
   llamarse `neto_acumulado`.
4. La nota de salud no cambia: la app busca lo pagado en el período para la nota y en el mes natural para la hoja.
5. «Te alcanza» y el consejo siguen contando lo apuntado a futuro, como la app.
6. Las reglas de `cuotas.css` y `metas.css` se limitan a los chips que son enlaces (Planificación). Los de Grupos, que dependían de
   ellas para no desbordar, las conservan por su nombre.
7. Se tocó `estadisticas/Grafica.tsx`, fuera del `toca:`: con el saldo real, la línea partía de cero y salía plana. Ahora se ajusta a
   su mínimo y su máximo, como `TrendProcessingHelper.calculateYDomain`. Ningún PR abierto toca ese fichero.

## Qué se hizo

- Las tres pestañas de Estadísticas se distinguen en el celular: la elegida con su nombre, las demás con su ícono.
- «Saldo» es el de tus cuentas y acaba en «Tu saldo hoy», en Tendencias y en el Panel (en el ejemplo, S/ 64,580.24; antes +S/ 5,405.04).
- Un pago hecho este mes ya no sale vencido en la hoja de Salud, elijas el período que elijas (fallaba en 4 de 9).
- «Hoy tienes» es el dinero de hoy, y las frases que acaban en fecha llevan un solo punto.
- Un gasto «opcional» marcado «esencial» a mano cuenta como esencial en la Comparativa.

Comprobado: 32 pruebas nuevas, y cada arreglo quitado a propósito hace fallar la suya; `typecheck`, `npm test` (1407) y `vite build` en
verde; y la web en Chromium con el Worker real sobre la nube falsa, antes y después, a 360-1280 px, en claro y en oscuro.
Capturas: https://claude.ai/artifact/C81xRAdCv2c8ydVLiUMSvA

## Falta para verlo publicado (Dan)

Desplegar el Worker a staging. No trae SQL.

## Encontrado, no tocado

- Distribución y los filtros de Estadísticas usan la necesidad de la subcategoría e ignoran la puesta a mano, en la web y en la app
  (`InsightsCalculator`, `NeedTrendHelper`, `PanelViewModel`). La Comparativa sí la respeta: el mismo gasto puede salir «opcional» en una
  pantalla y «esencial» en la otra.
