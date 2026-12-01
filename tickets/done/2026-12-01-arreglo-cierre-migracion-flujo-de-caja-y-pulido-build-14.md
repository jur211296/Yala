---
id: 2026-12-01-arreglo-cierre-migracion-flujo-de-caja-y-pulido-build-14
status: done
priority: high
area: "arranque, nuevo-registro, bienvenida"
created: 2026-12-01
updated: 2026-12-01
source: "Encargo de Jürgen (1-dic, 6:08): el cierre de la app al abrir (Sentry YALA-IOS-18) y tres pulidos del barrido de la build 14"
cards:
  - tablero-la-app-se-cierra-al-abrir-en-la-migracio-l8as
  - tablero-nuevo-registro-el-boton-guardar-ensena-e-yj6v
  - tablero-selector-de-categoria-supermerca-dos-y-t-xq5q
  - tablero-traer-mis-datos-de-icloud-con-el-perfil-sdkv
---

# Cierre al abrir tras borrar la cuenta en la nube (YALA-IOS-18) y tres pulidos de la build 14

## Qué pasaba

1. **La app se cerraba** (Sentry YALA-IOS-18, build 2.3 (13), iPhone 14, 30-nov 17:42). El informe del iPhone,
   simbolizado con el dSYM de la build 13, da `CashFlowOverrideLineMigration.migrateIfNeeded` línea 88 (`context.fetch`)
   desde la tarea diferida 16.4.9 del arranque. Los rastros del evento: `account/delete` a las 22:42:08 UTC, arranque
   nuevo a las 22:42:11 y el cierre a las 22:42:22. Borrar la cuenta en la nube cambia el almacén en caliente; la tarea
   del arranque viejo seguía esperando la sincronización (hasta 120 s) con el contexto del almacén soltado y, al
   despertar, leyó de él. No lo dispara ningún dato del usuario.
2. **«Guardar S/ 1049.50»** con el campo en «1,049.50»: el botón usaba el formateador del idioma (en español no agrupa 4
   cifras) y el campo agrupa cada 3 siempre.
3. **«Supermerca-dos y tiendas»** en la hoja «Categoría»: la celda (~77 pt) no tiene ancho para la palabra e iOS la
   partía con guion.
4. **Traer mis datos con el perfil a medias**: el resumen saludaba con el nombre y la conversación lo volvía a pedir.

## Qué cambió

1. La puerta común de las 17 tareas diferidas del arranque (`awaitPersonalStoreReady(for:)`) mira, tras esperar, que
   el contexto siga siendo el del almacén montado (`BootStoreLiveness`). Si se cambió, la tarea no hace nada; la hace el
   arranque nuevo.
2. El botón arma el número con la regla del campo (`MontoDelBotonGuardar`).
3. La rejilla usa `NombreDeRejillaSinPartir`: si la palabra más larga no cabe, dos líneas por palabras y la línea larga
   baja de letra. Vale para las diez pantallas que abren esa hoja.
4. La conversación sigue con sus tres preguntas y propone el nombre y la moneda de la copia (cambia el pin E03).

## Pruebas

- `YalaTests/ArregloCierreYPulidoBuild14/` (cuatro suites) y `YalaUITests/ArregloCierreYPulidoBuild14/PulidosBuild14UITests`
  (verde en el iPhone 17 Pro y en el SE).
- El pin E03 de `GroupsDoorAndFirstStepsTests` cambia: la conversación propone lo de la copia sin saltarse preguntas.
- Siete pruebas de cableado buscaban el texto `awaitPersonalStoreReady()` y ahora buscan `awaitPersonalStoreReady(for: context)`.
- El pulido 1 se reproduce con `Locale(identifier: "es_ES@rg=pezzzz")`, la configuración del iPhone de QA (medida en
  Sentry). El simulador no aplica esa región por argumentos de lanzamiento: el «antes» del botón es la captura del
  barrido en el iPhone 14.

## Lo que queda

- Las tareas del arranque que esperan algo más DESPUÉS de la puerta (el canal de Grupos, la reconciliación de
  uniones, congelar grupos huérfanos) pueden cruzarse con un cambio de almacén en esa segunda espera. Card aparte.
- En `es_ES@rg=pezzzz` el resto de la app sigue enseñando 4 cifras sin separador («S/ 1049.50» en el Panel y
  Registros) mientras los campos agrupan siempre. Card aparte: es una decisión de formato de toda la app.
