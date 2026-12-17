---
id: 2026-12-16-web-app-lo-roto-y-base
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-web-app-lo-roto-y-base (lote 1 de 23 de la auditoría de Yala web contra la app, YAL-528)
---
# Yala web: nada se queda colgado ni enseña cifras viejas

Primero de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. Arregla lo que confunde a
cualquiera y deja la base para que los demás lotes no choquen.

## Paso 0

- **Los archivos del lote son una lista cerrada** y no incluyen `Panel.tsx`, `Pagos.tsx`, `Presupuestos.tsx`, `api.ts` ni
  `i18n.ts`. Los avisos al pie y la recarga de esas tres pantallas se hacen desde `Shell.tsx`.
- **«12.345» se lee como doce mil**: un monto no lleva tres decimales. «0,125» sí es un decimal (ningún grupo de miles
  empieza por cero) y los formularios lo rechazan por pasar de dos. «-20» y «5+5» no son un monto: se rechazan.
- **Si la recarga falla y ya había datos**, se quedan a la vista con un aviso y «Reintentar». Borrarlos sería peor.
- **Sin las cuentas no se puede enviar un registro nuevo**: la divisa sale de la cuenta, y sin ella se guardaba en soles.
- Los avisos del servidor vienen en español. Se reconocen y se enseñan con los textos de la web, en los 16 idiomas.

## Qué cambia para quien usa la web

- **Sin red, se dice y se puede reintentar.** La Bandeja ya no se queda cargando para siempre. Registros ofrece
  «Reintentar» al fallar la carga o «Cargar más», sin perder lo ya cargado. En Ajustes, la lista de sesiones también.
- **Datos al día.** Al volver a la pestaña del navegador se recargan el Panel, la Bandeja y la sección abierta, una vez por
  minuto como mucho. El Panel se recarga además cada vez que entras en él. Si la recarga falla, lo dice.
- **Estadísticas** enseña siempre el período elegido, aunque el anterior llegue tarde.
- **Grupos**: al guardar un gasto o un pago cambian también la tarjeta y la cabecera. La nota de la lista ya no manda al iPhone.
- **Importes**: «5+5», «-20» y «0,125» ya no se guardan como 55, 20 y 125; el formulario pide un importe válido.
- **Nuevo registro**: si las cuentas no llegaron, lo dice y deja reintentar; no se envía con la divisa equivocada.
- **Bandeja** con más de 200 pendientes: lo dice («200+») y enseña los 200 más recientes.
- **Ajustes**: mensaje propio si no se pudo cerrar una sesión, y el correo no sale repetido como nombre.
- **Avisos del servidor** en Panel, Presupuestos y Pagos: una línea al pie.

## La base para los demás lotes

- **Textos por área:** `webapp/src/client/i18n/areas/<área>.ts`, un archivo con los 16 idiomas que exporta `TEXTOS`. No
  compila si falta un idioma o una clave, y `idiomas.test.ts` recorre la carpeta sola. La forma está en `comun.ts`.
- **Rutas de lectura:** una línea en `RUTAS` (`webapp/src/worker/rutas.ts`); `app.ts` no se toca.
- **Pedir y avisar:** `ultimoPedido`, `NoCargo`, `Desactualizado` (`Shell.tsx`) y `avisosAlPie` (`comun.ts`). Cada sección
  recibe `refresco`: cuando sube, vuelve a pedir lo suyo sin vaciar la pantalla.
- **CSS:** cada vista nueva importa el suyo desde su `.tsx`.

## Lo que queda para otros lotes

`Panel.tsx`, `Pagos.tsx` y `Presupuestos.tsx` no estaban en la lista de archivos. Al volver a la pestaña, Pagos y
Presupuestos enseñan un momento su esqueleto, y en el Panel parpadean Distribución y Planificación. Pagos y Presupuestos
piden además su ruta dos veces, una para los avisos (`AvisosDe` en `Shell.tsx`). Los lotes que rehacen esas pantallas
(Pagos, Presupuestos y Panel) lo quitan recibiendo `refresco` y enseñando ellas `avisosAlPie`.

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` (355 casos; nuevo `test/arreglos.test.ts`) y `npx vite build`.
- Recorrido en Chromium sin ventana contra el servidor de ejemplo, el mismo guion en la versión anterior (34 fallos) y en la
  nueva (todo bien): cada sección con `/api/*` en 503, la carrera de períodos, la recarga al volver, «Cargar más», guardar
  un gasto de grupo a 1280 y 390 px, y los importes.
- Capturas de antes y después a 390, 820 y 1280 px, en claro y oscuro. Sin desplegar: se verá cuando se despliegue el Worker.
