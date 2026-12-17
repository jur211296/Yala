---
id: 2026-12-16-web-app-salud-financiera
status: done
priority: medium
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-salud-financiera (lote 21 de 23 de la auditoría de Yala web contra la app, YAL-548)
---
# Yala web: Salud financiera con su detalle

Lote 21 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web no tenía la nota de salud
financiera: ni la tarjeta del Panel, ni la franja del Resumen de Estadísticas, ni la hoja con el detalle de cada parte.

## Qué se pide

- La nota con su anillo en el Panel y en Estadísticas › Resumen.
- El detalle: cada parte con su nota, el porqué y qué mirar, solo por reglas. La IA queda fuera.
- «Aún no hay datos suficientes», con lo que falta, y ningún número sin datos.
- Pro: sin Pro, la línea de Pro con «Ver Pro»; con Pro, nada.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-salud-financiera.md`), sección «Paso 0 — decisiones» (D1 a D10).

## Qué se hizo

- **Cálculo** (`webapp/src/worker/lecturas/saludCalculo.ts`): el port puro de `FinancialScoreCalculator` en días.
  Pesos 32/20/28/20, nota con dos de las tres partes de siempre y el peso repartido entre las que tienen datos,
  redondeo de Swift. Presupuestos por ciclo (solo los ciclos desde que se creó), ritmo por el hueco más largo hasta
  hoy, compromisos con cobertura y carga, lo que te queda y las alertas (presupuesto pasado, cuenta vigilada en
  negativo). También el titular, el mensaje de la tarjeta y lo que dice cada sección de la hoja.
- **Lectura** (`lecturas/saludFinanciera.ts`, ruta `/api/salud-financiera?periodo=…`): carga en paralelo presupuestos,
  pagos planificados, cuentas, saldos y el último registro; si falta una columna (`created_at`, las reglas del
  límite), el resto carga.
- **Pantalla** (`app/SaludFinanciera.tsx`, `salud-financiera.css`): la tarjeta con el anillo en SVG (índigo a rosa,
  como la app), el mensaje con un paso concreto, lo que falta y lo que la nota no ve. En el Panel, bajo «Tus
  finanzas», con el período del Panel y oculta si «health» lo está en Configurar Panel; en el Resumen, bajo la cifra,
  con el período elegido y las partes en barras. La hoja: nota, titular, consejo, una sección por parte (peso, estado,
  presupuestos con barras, lo que falta pagar este mes y el próximo pago, racha con la tira de 14 días, lo que te
  queda), «¿Cómo se calcula?» y, sin Pro, la línea de Pro. Tabla equivalente para lectores de pantalla. Carga y error
  con «Reintentar».
- Textos en `webapp/src/client/i18n/areas/salud-financiera.ts`, 16 idiomas, copiados de los `.lproj` de la app
  (`panel.health.*`, `saludDetalle.*`, `teQueda.*`). Propio de la web, solo el aviso del límite por regla.

## Cómo se comprobó

- `test/salud-financiera.test.ts`: 54 casos, con los de `FinancialScoreCalculatorTests` y
  `FinancialScoreFewDataAndAlertsTests` y sus mismos números. Tres mutantes (curva del exceso, hueco hasta hoy sin el
  −1, ciclos sin el filtro de creación) tumban tests.
- `npm run typecheck`, `npm test` (1245) y `npx vite build`, en verde.
- Capturas con las lecturas reales del Worker sobre la nube falsa de los tests, en claro y oscuro a 390, 820 y 1280
  px: Panel, Resumen, la hoja y una cuenta sin datos suficientes.

## Quedó fuera

- La regla del límite por ingresos o gastos: la web usa el monto escrito y lo avisa en la hoja.
- Los interruptores de Grupos de la app (sumar los gastos de grupo a Estadísticas y al Panel): la web no los lee.
- Ajustar un límite, los recortes sugeridos, los cobros repetidos y todo lo de IA.
- Desplegar el Worker: es de Dan.
