---
id: 2026-11-29-testflight-2-3-build-13
status: done
priority: high
area: "release, testflight"
created: 2026-11-29
updated: 2026-11-30
source: "Encargo de Jürgen (30-nov, Lima): subir Yala 2.3 (13) a TestFlight con todo lo de 2.3 mergeado"
---

# Yala 2.3 (13) a TestFlight

## Qué entró antes de archivar

| PR | Qué | Cómo entró |
|---|---|---|
| #1242 | Arreglo del CI de 2.3 (pruebas del flujo de caja el último día del mes) | Pasó a listo con auto-merge (08:42) |
| #1241, #1240 | Barrido de QA antes de la 13 · estabilidad de pruebas y gate | «Update branch» y su CI |
| #1235 | Robustez de avisos y correo | Choque solo en el índice de memoria de Frank: merge de 2.3 conservando las dos filas; dos tandas sin máquina en GitHub, relanzadas |
| #1237 | «≈» en Resumen y Planificación, cursor del monto, boleta estable, ciclo de la nube | Igual que #1235; cuatro intentos sin máquina; entró a las 14:36 |

Al archivar no quedaba ningún PR abierto contra 2.3.

## Subida

- Build 13, versión 2.3 (`asc builds next-build-number`: la última procesada era la 12). `CURRENT_PROJECT_VERSION`
  en los 24 bloques, app y extensiones.
- iCloud: el esquema de Producción de `yala` y `yala_dev` (`cktool export-schema`) coincide con el del repo, y
  `pendingProductionDeploy` está vacío. Medido dos veces (08:00 y tras los merges).
- **Extensión `YalaNotificacionSinDuplicar`, primera build que la lleva.** Faltaba el App ID de producción
  `com.jurgenschmidt.yala.NotificacionSinDuplicar`: creado con la llave de ASC (DZ92QUVR2C) con App Groups, igual
  que el de dev. La firma automática le asignó `group.com.jurgenschmidt.yala` al archivar.
  - En el `.xcarchive` y en el `.ipa`: la `.appex` está en `PlugIns/`, versión 2.3 (13), firmada «Apple
    Distribution» con el App Group, y `codesign --verify --deep --strict` pasa.
- `scripts/asc-preflight.sh`: OK. Export con `export-options-app-store.plist` y `asc builds upload`.
- dSYM a Sentry: los subió el post-action del archivado. No se pudieron asociar los commits a la release
  (sentry-cli no encuentra el SHA de la release anterior); no afecta a los dSYM.

## Notas y guía

- Notas «Qué probar» (es-MX): `docs/qa/testflight-2-3-13/notas-que-probar.txt`.
- Guía de novedades 2.3: delta de la build 13 (`docs/guias/novedades-2-3/delta_2026_11_30_build13.json`): 30
  ítems nuevos de 20 PR, 4 cambios, 8 PR descartados por no ser visibles. Artifact:
  https://claude.ai/artifact/DCdK3iFdof1A7f4zYmqAcr
- Resumen de la build: https://claude.ai/artifact/JbZoD5ZGBXrTcBN8pQqLgi

## Fuera

- Pase de estrés: no aplica, la subida no cambia la interfaz.
- No se envió a revisión de Apple.
