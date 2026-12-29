Yala
# Agregar la Gota y sus estados vacíos a Yala web
---
card: YAL-802
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-01-base
toca: webapp/src/client/app/mascota/Gota.tsx, webapp/src/client/app/mascota/GotaDice.tsx, webapp/src/client/app/mascota/Vacio.tsx, webapp/src/client/app/mascota/mascota.css, webapp/src/client/i18n/areas/mascota.ts, webapp/test/mascota.test.ts, webapp/src/client/app/Configurar.tsx, tickets/done/2026-12-28-web-rediseno-02-la-gota.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 2 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Llevar la Gota a la web con sus estados y gestos, el mensaje «La Gota te dice», los estados vacíos y un interruptor en Ajustes para mostrarla u ocultarla.

Toma el dibujo de `MascotaDibujo.swift`, `MascotaPose.swift` y `gota.js` de la maqueta. Crea los componentes y `mascota.css` en `webapp/src/client/app/mascota/`, los textos en `webapp/src/client/i18n/areas/mascota.ts` y la prueba en `webapp/test/mascota.test.ts`. La pieza siguiente la coloca en la barra lateral.

## Decisiones fijas de Jürgen

- Panel en dos columnas.
- La Gota en la barra lateral.
- Modo oscuro Azul noche.
- Cuentas en la barra lateral.
- Fondo plano sin degradados (el único degradado permitido es el del propio dibujo de la Gota). Tarjetas con borde fino.
- 6 tamaños de letra: 13, 15, 17, 22, 28 y 44. Letra del sistema e Inter donde no hay SF.
- Ámbar para presupuestos pasados, nunca rojo.
- Textos en español neutro latinoamericano y traducidos a los 16 idiomas donde corresponda.
- El índigo relleno es solo para la acción. Lo elegido va en blanco sólido (pestañas) o en tinte suave (menú, filas). Usa los tokens de la base y no agregues colores sueltos.
- Una sola Gota se mueve por pantalla, hasta 64 px en uso, y nunca encima de un monto.

## Qué NO hay que tocar

- No cambies las decisiones aprobadas ni las pantallas de otras piezas.
- No cambies los cálculos del servidor ni lo que hace cada acción, salvo lo que indique esta pieza.
- No toques la app de iPhone. No despliegues: esta entrega no incluye publicación.

## Cómo se sabe que está bien

- La pieza coincide con la versión 2 aprobada, sin textos superpuestos ni cortados.
- Capturas de antes y después en claro y oscuro a 1440, 900 y 390 px. Usa el arnés local, sin staging: ~/Claude/entregas/Yala--maquetas-rediseno-app-web/arnes/ en la Max (si trabajas en otra máquina, usa las pruebas web locales del repo).
- Las pruebas de esta pieza están en verde: en `webapp/`, corre las pruebas de vitest correspondientes, `webapp/test/base-visual.test.ts` y la comprobación de tipos (`npm run typecheck`); usa Playwright web si aplica.
- Commits y PR sin firma de IA.
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-02-la-gota.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en semi, sin decisiones vitales: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Tamaño** → cabe en un PR: los tres componentes, su estilo, sus textos, la prueba y una fila de Ajustes.
Por qué: no toca pantallas de otras piezas. Alternativa descartada: poner ya la Gota en pantallas; es de las piezas 3 a 13.

**D2 · ¿Dónde se guarda el interruptor?** → en este navegador, como el tema, en «En esta web».
Por qué: en el iPhone tampoco se sincroniza (`mascotaVisible`, `synced: false`). Alternativa descartada: guardarlo en la cuenta; pide cambiar el servidor.

**D3 · ¿Qué queda al ocultarla?** → el dibujo desaparece y el texto con su botón se queda.
Por qué: el consejo o el primer paso siguen sirviendo. Alternativa descartada: ocultar también el mensaje.

**D4 · ¿Cómo se cumple «una sola se mueve»?** → un turno común: gana el gesto de la pantalla, luego el saludo, luego la de la barra lateral; las que no se ven no cuentan.
Por qué: no depende de que cada pieza se acuerde. Alternativa descartada: elegirlo a mano en cada pantalla.

**D5 · ¿64 px o los 112 de la maqueta?** → 64 de tope, salvo en vacíos, esperas y entrada (`amplia`), que es lo que dice la maqueta aprobada.
Por qué: es la misma regla del iPhone. Alternativa descartada: 64 siempre; el vacío no coincidiría con la versión 2.

**D6 · Textos de los vacíos** → los de la maqueta, en los 16 idiomas y en un solo archivo.
Por qué: las piezas 4 a 13 van en paralelo y chocarían ahí. «Cuentas claras» no promete «te aviso»: la web no manda avisos.

**D7 · Muestra «Del tema» del avatar** → color plano. La pieza 1 dejó ese degradado para la 2 o la 13, y esta ya abre `Configurar.tsx`.

**D8 · Una línea fuera de `toca:`** → `webapp/test/idiomas.test.ts` suma `mostrarGota` a su lista de textos iguales al español.
Por qué: «Mostrar a Yala IA» se escribe igual en portugués y es el texto que ya usa la app. Alternativa descartada: otra redacción en portugués solo para la web.
