---
id: 2026-12-16-web-app-tendencias-y-comparacion
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-tendencias-y-comparacion (lote 12 de 23 de la auditoría de Yala web contra la app, YAL-539)
---
# Yala web: Tendencias con saldo, agrupación y comparación

Duodécimo de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. Tendencias en la web era una
gráfica fija de los últimos seis meses, sin saldo, sin comparación y con las cifras cortadas con «…» en el celular.

## Qué se pide

- Entradas, salidas y saldo en el tiempo, por día, semana, mes o año según el período.
- El período anterior en la misma gráfica.
- Total, por cuenta y por divisa.
- Gasto por día de la semana.
- Gráficas SVG propias, con tabla para lectores de pantalla y cifra al pasar o tocar.
- En el celular, entradas y salidas de cada tramo enteras.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-tendencias-y-comparacion.md`), sección «Paso 0».

## Qué se hizo

- **Ruta nueva `/api/estadisticas/tendencias`** (`webapp/src/worker/lecturas/tendencias.ts`) con el período y los
  filtros de la pantalla. Suma con la regla de Resumen (`filasDe`), así que las barras de un período suman su Resumen.
  `/api/estadisticas` no cambia.
- **Agrupación** de la app (`cashFlowGrouping`): por día en semana, 7 y 30 días, mes y mes pasado; por mes en año, año
  pasado, todo y rango; por año con más de tres años de datos. Los tramos vacíos también salen y el primero y el último
  se recortan al período.
- **Tarjeta de tendencia**: saldo, entradas o salidas acumulados en el período, con su variación y el botón «Ver el mes
  anterior» (o la semana, los 7 o 30 días, el período) que superpone el anterior en punteado, hasta el día equivalente.
  «Todo el tiempo» no compara. En «Solo gastos», solo salidas.
- **Entradas y salidas**: barras por tramo en Total, Por cuenta (una tarjeta con varias divisas es una sola cuenta, en
  la divisa principal) y Por moneda (cada una en la suya), con sus totales y variaciones.
- **Lista de tramos** con movimiento, el más reciente arriba: en el celular «Entradas» y «Salidas» se parten en dos
  líneas en vez de cortarse.
- **Gasto por día de la semana** (`WeekdaySpendingCalculator`, `WeekdayDataSufficiency`): promedio por cada vez que sale
  el día, ordenado desde el primer día de la semana de la app, «En una semana gastas» o «En estos N días gastaste», el
  día más caro con sus tres frases, y la espera de cuatro semanas desde el primer registro.
- **Gráficas** en `estadisticas/Grafica.tsx`: SVG al ancho real, cifra al pasar el puntero, al tocar o con las flechas
  del teclado, y una tabla oculta con los mismos datos para lectores de pantalla.
- Textos en `webapp/src/client/i18n/areas/tendencias.ts`, 16 idiomas, todos con su clave de los `.lproj`.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (863, 63 nuevas en `test/tendencias.test.ts`) y `npx vite build`, en verde.
- Las pruebas pasan a vitest los casos de `BalanceTrendCalculatorTests`, `WeekdaySpendingCalculatorTests` y la tarjeta
  con pocos datos de `EstadisticasPocosDatosTests`, con los mismos números; y contra la nube falsa, que en los nueve
  períodos y con filtros las barras suman lo mismo que Resumen.
- Servidor de ejemplo con datos generados por el propio Worker: Tendencias en claro y oscuro a 390, 820 y 1280 px, la
  cifra al tocar con el mes anterior superpuesto, Por cuenta y «Todo el tiempo».

## Diferencias con la app, a propósito

- Un movimiento **sin categoría** cuenta por su signo, como en el resto de Estadísticas; `BalanceTrendCalculator` lo
  dejaba fuera.
- Una **devolución** resta de su lado; `BalanceTrendCalculator` sumaba su magnitud. En el día de la semana se suma en
  magnitud, como `WeekdaySpendingCalculator`.

## Quedó fuera

- El campo `tendencias` de seis meses de `/api/estadisticas` sigue calculándose y ya no lo pinta ninguna pantalla: sus
  tipos y pruebas no estaban en el toca.
- Las frases de Tendencias de la app (`TrendInsightLogic`) no estaban pedidas.
