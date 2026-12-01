---
id: 2026-12-01-promover-cuarentena-a-bloquear
status: done
priority: high
area: qa
created: 2026-12-01
updated: 2026-12-01
source: encargo 2026-12-01-promover-cuarentena-a-bloquear-y-medir-verificacion (promoción prevista el 17-nov en la propuesta de verificación)
---
# Medir el modo observar de verificación y decidir si la cuarentena pasa a bloquear

Card del tablero: «Promover la cuarentena de pruebas inestables a bloquear y medir el modo observar de
verificación» (`tablero-promover-la-cuarentena-de-pruebas-inesta-82cc`).

## Resultado

**No se promovió.** La medición (`docs/verificacion/medicion-2026-12-01/README.md`) cumple dos criterios de
«problema serio»: 24 de 192 PR con unit (12,5 %) tuvieron un rescate fuera de lista, y
`PanelVueltaSinRecalcularTests` cae a diario sin ticket ni dueño. El modo sigue en `observar`; la decisión
(opciones A, B y C) es de Jürgen.

- Salen de `qa/cuarentena.json` las 7 entradas de divisas, vencidas hoy y arregladas desde el 17-nov (0
  rescates después del arreglo). Quedan las 2 de UI de la nocturna (vencen el 9-dic).
- `ci-qa.md` dice el estado y cómo medir antes de promover.
- Bancos `cuarentena-test.sh` y `ci-reintentar-rojos-test.sh` en verde sin cambios.

## Cifras de verificación

- Commits con `Verificado:`: 567 de 597.
- PR de arreglo con `Origen:`: 0 de 78.
- Revisión de escapes: sí, una (17-nov); no usó las líneas `Origen:`.
- Rescates fuera de lista: 54 en 47 corridas.
