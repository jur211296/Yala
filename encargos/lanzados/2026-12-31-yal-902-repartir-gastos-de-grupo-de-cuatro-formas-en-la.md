# Repartir gastos de grupo de cuatro formas en la web, con categoría y otra moneda
---
card: YAL-902
escrito: 2026-12-30
---

> Encargo de la card YAL-902 de Linear (https://linear.app/yala-pe/issue/YAL-902/repartir-gastos-de-grupo-de-cuatro-formas-en-la-web-con-categoria-y), proyecto Yala. Lo bajó `lanzar-sesion --card`.

## Contexto

Sigue a YAL-853, que dejó listo el servidor y se cortó por tamaño (ADR-152). Lleva a las pantallas de Yala web el reparto por monto, porcentaje y proporciones. Encargo completo: /Users/jur/Claude/entregas/Yala--paridad2-grupos/continuacion.md (en la Mini), para encolar con lanzar-sesion como «paridad2-grupos-repartir».

## Qué hacer

Resolver el ticket 2026-12-29-paridad-grupos-repartir-de-otras-formas (GRU-05, 07, 09, 25 y 58) en Yala web. El encargo entero, que manda sobre este resumen, está en el repo: encargos/pendientes/2026-12-30-paridad2-grupos-repartir.md (entra con el PR 1792).

depende: Yala/paridad2-grupos
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/RepartoGasto.tsx, webapp/src/client/app/grupos-detalle.css, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/grupos-reparto.ts, webapp/src/worker/groupsWrite.ts, webapp/src/worker/groups.ts, webapp/test/paridad2-grupos/, tickets/backlog/2026-12-29-paridad-grupos-repartir-de-otras-formas.md, tickets/done/2026-12-29-paridad-grupos-repartir-de-otras-formas.md

## Cómo se sabe que está bien

Una cena de S/ 100 al 70 y 30 % guarda 70 y 30, y al pasar a S/ 120, 84 y 36. Lleva categoría, admite otra moneda, y en un grupo de dos basta un toque. Pruebas en verde y ticket en done.

## Qué NO tocar

Otros tickets de paridad. No desplegar ni aplicar SQL.

## Paso 0

Las decisiones D1 a D11 de `encargos/lanzados/2026-12-29-paridad2-grupos.md` siguen en pie. Las que faltaban, resueltas por la sesión:

- **R1 · Una sola pieza de reparto.** `RepartoGasto.tsx` la usan crear y editar: selector de modo, personas, insignia y opciones rápidas. Así las dos hojas no divergen.
- **R2 · Editar sin tocar el reparto no lo cambia.** Se mandan las partes guardadas sin modo (GRU-03). Si cambia el importe y el modo no es exacto, se recalcula con sus porcentajes o proporciones.
- **R3 · En monto exacto, cambiar el importe no reescribe lo de nadie:** la insignia dice lo que falta o sobra y no se guarda hasta que cuadre.
- **R4 · Sin categorías no hay selector.** Una cuenta «solo Grupos» no las tiene; el campo no sale. La categoría guardada que no es tuya se enseña con su nombre y se conserva.
- **R5 · El cambio para Saldar va en un campo aparte** (`cambio`), con las 54 divisas y solo si el grupo ve las deudas en una moneda. `tasas` no crece: las estadísticas y sus pruebas la leen entera.
- **R6 · Grupo nuevo de reparto por defecto:** si el grupo tiene un modo por defecto, el gasto nuevo abre en él, como en la app.
