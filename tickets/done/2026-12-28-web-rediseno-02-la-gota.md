---
id: 2026-12-28-web-rediseno-02-la-gota
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 2 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-802.
---
# App web: la Gota, su mensaje y los estados vacíos

**Qué cambia para quien usa la web.** En Ajustes › En esta web hay un interruptor nuevo, «Mostrar a Yala IA», con la Gota al lado. Se guarda en ese navegador y viene encendido. Las demás pantallas la estrenan con las piezas 3 a 14.

## Qué quedó hecho

- `app/mascota/Gota.tsx`: el dibujo del iPhone, con sus 18 estados.
- `app/mascota/GotaDice.tsx`: «La Gota te dice», con botones y algo opcional a la derecha.
- `app/mascota/Vacio.tsx`: el estado vacío, con nueve textos aprobados en los 16 idiomas (`i18n/areas/mascota.ts`).
- `app/mascota/mascota.ts`: si se muestra y cuál se mueve. `mascota.css`: estilo y gestos.
- La muestra «Del tema» del avatar es de un solo color (pendiente de la pieza 1).

## Para las piezas que siguen

- **Barra lateral (3):** `<Gota lado={44} mov="viva" />`; en el celular, 48. Si la persona la ocultó, `Gota` no pinta nada: `useGotaVisible()` lo dice.
- **Consejo:** `<GotaDice estado="presupuestoPasado" acciones={…}><b>La idea.</b> El resto.</GotaDice>`. Dentro de `.cd` el globo sale gris y sin cola.
- **Vacío:** `<Vacio de="metas" accion={<button className="btn-p">…</button>} />`. Una búsqueda sin resultados usa `estado`, `titulo` y `texto` propios. El botón lo pone cada pantalla.
- **Movimiento:** `gesto` (ciclo del estado), `saluda` (una vez), `viva` (respira) o `quieta`. Solo se mueve una por página, sin que la pantalla haga nada. Con «Reducir movimiento», ninguna.
- **Tamaño:** se topa en 64 px. `amplia` lo quita y es solo para vacíos, esperas y la entrada.
- **Promesas:** los vacíos de presupuestos y pagos dicen que Yala avisa; ese aviso llega al iPhone.
- **Para ver los gestos en la Mini:** el Chrome del arnés hereda «Reducir movimiento» y la Gota sale quieta. Usa `capturar-con-movimiento.mjs`, en `~/Claude/entregas/Yala--web-rediseno-02-la-gota/arnes/`.

## Comprobado

Capturas de Ajustes, los 18 estados, el mensaje y los vacíos en claro y oscuro a 1440, 900 y 390 px con el arnés local, y los vacíos en alemán a 390: sin cortes ni desbordes. En un navegador con movimiento se anima una sola Gota y el saludo termina. No se probó contra staging ni se desplegó.
