---
id: 2026-12-30-devoluciones-e-calculo-web
status: done
priority: high
area: "web, reports, mcp"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 3 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Calcular «Mi parte» igual en la web y en el servidor

Sesión 5 de 15 de la cadena de devoluciones (YAL-922), sobre `2026-12-30-devoluciones-e-calculo-iphone` (YAL-921). La
persona aún no ve nada: falta la pantalla para unir.

## Lo que hereda la siguiente sesión

- **El cálculo**: `buildGroupAdjustment` de `shared-core/src/logic/groups.ts` y `logic/devoluciones.ts`. Una lectura nueva de
  la web pasa por `loadGroupAdjustment`; si es de una sola cuenta, por su `refundsOnly`.
- **Los casos** se leen del JSON del iPhone: un caso nuevo ahí se prueba solo en los tres sitios.
- **Nadie escribe la unión desde la web todavía.**

## Resolución

Terminado el 2026-12-31. S/ 100 con devoluciones de 30, 30 y 25 cuenta 15 en el conector, en el resumen para Yala IA y en
Panel, Estadísticas, Registros, presupuestos, cuentas y Flujo de caja de la web, en la fecha del gasto. Los saldos siguen al
dinero real y un gasto sin devoluciones da las cifras de antes.

La lectura funciona aunque la nube no tenga la columna. **Falta desplegar** gateway, conector y web, después del SQL
«devoluciones_2_4».
