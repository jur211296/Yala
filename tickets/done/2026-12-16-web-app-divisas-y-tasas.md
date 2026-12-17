---
id: 2026-12-16-web-app-divisas-y-tasas
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
source: encargo 2026-12-17-web-app-divisas-y-tasas (lote 23 de 23 de la auditoría de Yala web contra la app, YAL-550)
---
# Yala web: tus divisas, las tasas y cuánto ganaste o perdiste con el cambio

Último de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web convertía todo a tu divisa
y no decía con qué tasa, ni por qué una cifra lleva «≈».

## Qué se pide

- Divisa preferida, secundarias y tabla de tasas, con su fecha, en Ajustes.
- Tarjeta «Tipo de cambio» en el Panel.
- Ganancia o pérdida cambiaria con su detalle por divisa.
- Por qué una cifra lleva «≈»: qué divisa y qué día no tenían tasa.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. La ganancia o pérdida es el cálculo de la app (`FXPnLLogic`, lotes FIFO), portado a
   `webapp/src/worker/lecturas/cambio.ts` con los 21 casos de `FXPnLLogicTests` y los mismos números.
2. Cuentas: las que suman en «Tu saldo hoy» de la web (`sumsInBalance`), sin el filtro del Panel: el saldo grande de la
   web no lo sigue y la tarjeta explica esa cifra. En la app sigue al filtro de cuentas del saldo.
3. La tasa de la tabla es `convertOn(1, divisa, principal, hoy UTC)`, la función con la que el núcleo convierte el saldo
   de hoy. Una prueba lo ata contra `computeBalances`.
4. Ajustes, sección «Moneda y tipo de cambio»: principal, secundarias y las 53 tasas en una hoja con buscador, la fecha
   de la última actualización y «≈». Arriba las tuyas; sin continentes (la web no tiene ese catálogo). Por debajo de
   0,01 la tasa se lee al revés, como la app.
5. «Monedas secundarias» sale de «Personalización» y pasa a la sección nueva.
6. «≈»: cada tasa aproximada dice qué divisa no tenía tasa el día UTC de hoy y de qué día salió la usada, o que salió de
   la tabla de referencia. La ganancia lo dice por divisa, y también si la tasa de entrada guardada era provisional.
7. Tarjeta «Tipo de cambio»: en Tendencias, como en la app. Las secundarias (hasta 2) o, sin ellas, las divisas de tus
   cuentas con el aviso de dónde se eligen; con una sola divisa no sale. Gráfica propia con el eje ajustado a mín–máx
   (la `Lineas` de Estadísticas arranca en cero y aplanaría las tasas), agrupación día/semana/mes de la app, media por
   tramo y tabla para lectores.
8. Tarjeta de ganancia: tras el saldo y antes de «Tus finanzas», solo si pasa el umbral de la app; abre su detalle por
   divisa en una hoja. En «Solo gastos» no sale.
9. Rutas nuevas de solo lectura: `/api/divisas`, `/api/divisas/serie`, `/api/divisas/cambio`. Sin SQL ni escrituras.
10. Textos de la app en los 16 idiomas; lo propio de la web, traducido aquí.

## Qué quedó fuera

- La nota de la app «El tipo de cambio de entrada es un promedio de todos tus registros…» (`panel.fxPnL.averageNote`):
  contradice el cálculo por lotes. La web dice cómo se calcula de verdad (`notaFifo`).
- Agrupar la tabla por continente y tocar la gráfica para aislar una divisa: la app los tiene; la web no.
