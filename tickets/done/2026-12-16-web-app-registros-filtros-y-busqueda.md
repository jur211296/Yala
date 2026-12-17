---
id: 2026-12-16-web-app-registros-filtros-y-busqueda
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-web-app-registros-filtros-y-busqueda (lote 3 de 23 de la auditoría de Yala web contra la app, YAL-530)
---
# Yala web: filtrar y buscar Registros como en la app

Tercero de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.

## Paso 0

- **Los filtros los aplica el servidor, y se escriben una vez.** La lista, «Te queda», el total de cada día y el CSV usan las
  mismas condiciones, así que la cifra es la suma de lo que se ve.
- **Todo va por identificador**, también desde ⌘K.
- **La dirección solo lleva período, cuentas y categorías.** `navegacion.ts` no está en los archivos del lote y cada dato de
  la dirección admite 200 letras (cinco identificadores). El resto va en el historial: Atrás y recargar lo conservan, pero
  un enlace copiado no lleva etiquetas, tipo, necesidad, moneda, monto ni nota.
- **Las reglas son las de la app, también donde la web hacía otra cosa** (siguiente apartado).
- **Se elige en borrador y se aplica de una vez**, como la hoja de la app. Cerrarla sin aplicar no pregunta.

## Qué cambia para quien usa la web

- **Período:** los nueve de la app, con flechas al anterior y al siguiente, y los días que cubre al lado. Un mes entero se
  llama por su nombre («noviembre de 2026»).
- **Filtros:** varias cuentas (también archivadas), categorías y subcategorías, etiquetas, tipo, necesidad, moneda, monto y
  nota, para mostrar solo eso o para ocultarlo. Lo aplicado sale en chips que se quitan con un toque, con «Limpiar».
- **Buscar:** nota, categoría, subcategoría, cuenta, etiqueta e importe, sin mirar tildes. También desde ⌘K.
- **«Te queda»** y lo gastado de cada día siguen ahí con los filtros puestos.
- **⌘K:** una subcategoría abre Registros con su chip («Solo Taxi»). Con el campo vacío salen las búsquedas recientes, que
  se guardan solo en ese navegador, no en equipos compartidos, y se borran al cerrar sesión.

Cambios por seguir la app, que se pueden notar:

- «Este mes» acaba hoy: lo fechado después se ve con un período personalizado. «Todo el tiempo» son diez años.
- Los registros de una cuenta excluida de las estadísticas y sin archivar ya no salen en la lista. Su enlace directo sí abre.
- El recuento junto a «Te queda» es el de los registros que se ven, no solo los que suman.

## Diferencias con la app

- **Tipo:** en la app, «Gastos» e «Ingresos» incluyen transferencias y ajustes de saldo. Aquí «Gastos» son los que la fila
  llama gasto, y las transferencias tienen su opción.
- **Necesidad:** filtra por la de la subcategoría, como la app. Si un registro tiene otra puesta a mano, su píldora puede
  decir una cosa y el filtro otra. Pasa igual en el iPhone.
- **Italiano y portugués:** cuatro textos se dicen con otra palabra, porque los de la app son iguales que en español y
  `idiomas.test.ts` los toma por sin traducir.

## Para los demás lotes

- **Períodos:** `lecturas/periodos.ts` (límites, flechas, cómo se escribe en la dirección) sirve al Worker y a la página.
  `calendarioDe(ctx)`, en `lecturas/registros.ts`, da hoy y el primer día de la semana con la zona guardada.
  `SelectorPeriodo`, en `RegistrosFiltros.tsx`, es el control.
- **Más filtros en la dirección:** se apuntan en `EN_LA_DIRECCION` (`navegacion.ts`) y se leen en `desempaquetar` (`api.ts`).
- **Pruebas:** el PostgREST falso (`test/fakes.ts`) ejecuta filtros, orden y páginas. Un operador que no conozca hace fallar
  la prueba.

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` (487) y `npx vite build`.
- Las 71 consultas distintas que generan las pruebas se lanzaron contra el PostgREST de staging con la clave pública y sin
  sesión: las acepta todas. No devuelve datos a nadie sin entrar, así que esto comprueba la sintaxis y los tipos, no los
  resultados.
- Recorrido en Chromium de la página con el Worker de verdad y datos inventados, y axe (WCAG 2 A y AA) en la lista con
  filtros y la hoja, a 390, 820 y 1280 px, claro y oscuro: sin fallos.
- Sin probar: cuánto tarda «Todo el tiempo» con un historial grande de verdad, y Safari.
