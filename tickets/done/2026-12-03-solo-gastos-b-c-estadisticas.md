---
id: 2026-12-03-solo-gastos-b-c-estadisticas
status: done
qa-status: passed
priority: medium
area: "solo-gastos, statistics"
created: 2026-12-03
updated: 2026-12-03
source: "encargo «Estadísticas con «Solo gastos»: sin ingresos en ninguna vista y estado «Sin gastos aún» en el hero» (3-dic-2026) · cards `tablero-solo-gastos-lote-b-estadisticas-sin-ingr-6vyb` y `tablero-solo-gastos-lote-c-hero-de-estadisticas-sv28` · lotes B y C de la auditoría `2026-12-02-auditoria-solo-gastos-2-4` · rama 2.3.1"
---

# Estadísticas en «Solo gastos»: sin ingresos y un vacío que lo dice

Con «Solo gastos» activo, Estadísticas seguía enseñando ingresos en dos sitios y, sin gastos, dejaba el hero de Resumen
con solo la píldora del período. Registros culpaba además a unos filtros que la persona no había puesto. Informe:
`docs/analisis/auditoria-solo-gastos-2-4/informe.md` (R1, R2, C1, C2, K6).

## Qué cambia para quien usa Yala

- **Distribución › Flujo de dinero (R1):** el flujo empieza en «Gastos». Ya no salen el sueldo ni «Diferencia». Lo
  planificado («Recurrentes», «Suscripciones») se queda. En el iPhone se ven Gastos y categorías; al tocar una
  categoría, también sus subcategorías. En el iPad, las tres columnas a la vez.
- **Tendencias › Tu mes en pocas palabras (R2):** desaparecen «Tus ingresos cubren el X %…» y la frase de «ningún
  ingreso». Tampoco le llegan a la IA de Pro.
- **Hero sin gastos (C1 y K6):** las cuatro pestañas dicen «Gastos del período». Si el período está en curso, dicen
  «Sin gastos aún». Si ya cerró, dicen «Sin gastos en este período». El cuerpo vacío de cada pestaña dice lo mismo.
- **Registros sin gastos (C2):** cuando el único filtro es el del modo, ya no sale «No hay registros con estos filtros»
  ni «Limpiar filtros». Con un filtro de verdad puesto, sigue como antes.
- **Fuera de «Solo gastos» no cambia nada.**
- **Panel:** se queda en S/ 0.00. El informe lo pone entre lo que «está bien y no se toca».

## Qué quedó fuera

- **C5** («Entradas y salidas» en Tendencias): lo hace el lote A, PR #1290.
- **Texto de ayuda del Sankey:** `panel.widgetInfo.sankey.whatA` sigue diciendo «por dónde entra (ingresos)», también
  en el modo.

## Cómo se probó

- Unit: `YalaTests/SoloGastosEstadisticas` (27 casos, 5 suites). Más las suites vecinas del Sankey, de los bullets de
  Tendencias, del hero limpio y de la fluidez de Estadísticas: 159 casos en verde.
  - El mutante que quita el filtro de ingresos del Sankey pone en rojo los dos casos del modo.
- XCUITest:
  - `SoloGastosEstadisticasVacioUITests` (nuevo): las cuatro pestañas en curso, Registros y el mes pasado.
  - `ExpensesOnlyHeroesUITests`: sigue verde.
- Simulador, iPhone 17 Pro. Probado con gastos (`realista`), sin gastos (`sin-registros`), en curso, cerrado y con el modo
  apagado.
  - Capturas del antes y el después: `~/Claude/entregas/2026-12-03-solo-gastos-b-c-estadisticas/evidencia/`
    (`antes.png`, `despues.png` y una por pantalla). Los dos compuestos también en
    `capturas/2026-12-03-solo-gastos-b-c-estadisticas/`.
- No pide iPhone: nada de esto depende del aparato.
