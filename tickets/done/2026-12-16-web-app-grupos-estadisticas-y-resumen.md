---
id: 2026-12-16-web-app-grupos-estadisticas-y-resumen
status: done
priority: medium
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-grupos-estadisticas-y-resumen (lote 20 de 23 de la auditoría de Yala web contra la app, YAL-547)
---
# Yala web: estadísticas, presupuesto y resumen para compartir de un grupo

Lote 20 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. En la web, un grupo solo tenía
Saldos, Gastos y Pagos: no se veía cuánto se gastó por categoría ni por mes, ni el presupuesto del grupo, ni había
forma de mandar el resumen al chat del grupo o sacar los gastos a un CSV.

## Qué se pide

- Una pestaña «Estadísticas» por grupo: total, mi parte, quién puso más, categorías y tendencia mensual, por divisa.
- El presupuesto del grupo, en lectura: gastado, tope y estado.
- Un resumen para compartir como texto e imagen, armado en el navegador y en tercera persona.
- Exportar los gastos del grupo a CSV.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-grupos-estadisticas-y-resumen.md`), sección «Paso 0 —
decisiones» (1 a 8).

## Qué se hizo

- **Lógica** (`webapp/src/worker/lecturas/grupoEstadisticas.ts`): port de `GroupStatsViewModel` (períodos, «Todas» las
  divisas, categorías convertidas, mi parte), `GroupBudgetLogic` (tope, saldo inicial fuera, conversión con «≈»,
  medio céntimo de tolerancia, umbrales) y `GroupShareableSummaryLogic` (bloques por divisa, «Simplificar», «una sola
  moneda»), más el CSV de `GroupsExportBuilder` para un grupo.
- **Servidor** (`webapp/src/worker/groups.ts`): `/api/grupos/detalle` manda además quién soy, las tasas a la divisa del
  grupo, el presupuesto, el resumen, mi balance y, por gasto, la clave de quien pagó y mi parte. Sin la columna del
  tope, no hay presupuesto y el resto carga.
- **Pantalla**: pestaña Estadísticas (`GrupoEstadisticas.tsx`) con dona y barras en SVG y su tabla para lectores de
  pantalla; la tarjeta del presupuesto arriba de Gastos; la hoja «Resumen del grupo» (`GrupoResumen.tsx`) con la
  imagen en un `canvas`, «Descargar imagen», «Copiar texto» y «Compartir» donde el navegador lo admite.
- Textos en `webapp/src/client/i18n/areas/grupo-estadisticas.ts`, 16 idiomas, de los `.lproj` de la app; 5 son de la
  web. «3 meses» y «6 meses» los escribe `Intl` con la unidad del idioma.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (1189, 81 nuevas en `test/grupo-estadisticas.test.ts`) y `npx vite build`, en verde.
- Los casos de `GroupStatsViewModelTests`, `GroupBudgetLogicTests` y `GroupShareableSummaryLogicTests` con los mismos
  números; el total por categorías es el del grupo; el texto del resumen sin «Tú», «Yo» ni «Me deben» en los 16
  idiomas; el servidor contra la nube falsa.
- Capturas del servidor de ejemplo en claro y oscuro a 390, 820 y 1280 px.

## Quedó fuera

- En «Todas», la app convierte las categorías a la divisa preferida; la web, a la del grupo (la del detalle no conoce
  la preferida).
- Editar el presupuesto y los avisos de umbral: la web sigue en lectura.
- Desplegar el Worker: es de Dan.
