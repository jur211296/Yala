---
id: 2026-12-16-web-app-direcciones-foco-y-contraste
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-web-app-direcciones-foco-y-contraste (lote 2 de 23 de la auditoría de Yala web contra la app, YAL-529)
---
# Yala web: Atrás, enlaces y teclado funcionan en todas las pantallas

Segundo de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.

## Paso 0

- **La dirección manda.** Qué sección, qué detalle, qué filtros y qué pestaña se ven salen de la dirección del navegador. Solo
  viajan los datos de una lista cerrada por sección: un importe o un texto buscado no puede llegar ahí por descuido.
- **Lo que se abre encima** (hojas, búsqueda) y el texto buscado van en el estado del historial, que no se ve en la dirección.
- **`/presupuestos/<id>` y `/pagos/<id>` abren su sección.** Su detalle no existe todavía: lo construyen los lotes 8 y 9.
- **Los archivos del lote son una lista cerrada.** `Panel.tsx` y `Estadisticas.tsx` no están: el carrusel de cuentas se hace
  alcanzable desde `Shell.tsx`, y la pestaña y el período de Estadísticas en la dirección quedan para el lote 4.
- **Atrás en escritorio:** con un registro o un grupo ya abierto al lado, elegir otro ocupa su mismo paso. Atrás vuelve a la
  lista, no por cada uno que se miró.

## Qué cambia para quien usa la web

- **Atrás y Adelante** cierran y abren el grupo, el registro y las hojas. Antes, Atrás dentro de un grupo sacaba de Grupos.
  Al volver, la lista está donde estaba. Recargar deja en el mismo sitio, también con una hoja abierta.
- **Enlaces:** cada grupo y cada registro tiene su dirección. Los filtros de Registros y la pestaña del grupo van en ella. Un
  enlace a un registro que no está en la lista lo busca entre los 2.000 más recientes; si no sale, lo dice.
- **Búsqueda ⌘K:** al cerrar un registro vuelven los resultados.
- **Pestaña del navegador:** «Registros · Yala», «Grupos · Yala»…, sin nombres ni importes.
- **Hojas:** el tabulador no se sale, Esc cierra solo la de arriba, lo de detrás no se desplaza y el foco vuelve al botón que
  la abrió. Con el teclado del teléfono abierto, la ✕ de «Nuevo registro» sigue a la vista.
- **Se lee mejor:** etiquetas, «Administra», decimales de Grupos, pestaña activa, variaciones y «Cerrar» pasan de 4,5:1. También
  las notas al pie, el buscador de la barra lateral y los presupuestos inactivos, que axe no sabía medir.
- **Teclado y lectores de pantalla:** «Saltar al contenido», las cuentas del Panel son alcanzables en el celular y se avisa del
  cambio de sección.

## Para los demás lotes

- **Un dato nuevo en la dirección** se apunta en `EN_LA_DIRECCION` (`navegacion.ts`). Lo que no esté ahí no se escribe ni se lee.
- **Un detalle nuevo** lee `dir.id` (ya funciona para `/presupuestos/<id>` y `/pagos/<id>`) y se cierra con `nav().cerrar(<su lista>)`.
- **Una hoja nueva** es `<Hoja>`: se abre con `nav().abrir({ tipo: "…" })`, se pinta con `capaDe(paso, "…")` y se cierra con
  `nav().cerrar()`. `hoja.test.ts` falla si una pantalla se hace la suya.
- **Estadísticas** (lote 4): su pestaña y su período aún no van en la dirección. **Panel** (lote 16): que ponga `tabIndex={0}` al
  carrusel y se quite el efecto de `Shell.tsx`.

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` y `npx vite build`.
- Recorrido de 98 comprobaciones contra el servidor de ejemplo, en Chromium y en WebKit: en la versión anterior fallan 45 (en
  Chromium); en la nueva, ninguna.
- axe (WCAG 2 A y AA) en 19 vistas a 390, 820 y 1280 px, claro y oscuro: 40 fallos distintos antes, ninguno ahora.
- Sin iPhone: el teclado del teléfono se simuló.
