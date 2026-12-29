Yala
# Rediseñar las hojas de Yala web y hacer el repaso final
---
card: YAL-814
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-04-panel, Yala/web-rediseno-05-registros, Yala/web-rediseno-06-bandeja, Yala/web-rediseno-07-presupuestos-y-pagos, Yala/web-rediseno-08-cuotas-y-metas, Yala/web-rediseno-09-grupos-y-personas, Yala/web-rediseno-10-estadisticas, Yala/web-rediseno-11-reportes-comparativa, Yala/web-rediseno-12-reportes-flujo-de-caja, Yala/web-rediseno-13-yala-ia-entrada-cuentas-y-ajustes
toca: webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/apuntar/apuntar.css, webapp/src/client/app/formulario.css, webapp/src/client/app/Hoja.tsx, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/Importar.tsx, webapp/src/client/app/importar.css, tickets/done/2026-12-28-web-rediseno-14-hojas-y-repaso-final.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 14 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Rediseñar las hojas de nuevo registro, búsqueda e importación, y después hacer un repaso final de toda la web en ancho medio, modo oscuro, contraste y textos largos en los 16 idiomas.

Corrige en los archivos de esta pieza los problemas que encuentres. Si el repaso encuentra problemas en otras pantallas, anótalos con su captura en el resumen de cierre.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-14-hojas-y-repaso-final.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en una sesión?** → Sí: tres hojas y un barrido.
Por qué: son 7 archivos de código y el repaso va por script. Alternativa descartada: partir el repaso; las pantallas solo se anotan.

**D2 · La pieza 12 (Flujo de caja) sigue en el PR 1764, sin mergear** → sigo sin ella y la repaso en su rama aparte.
Por qué: no comparte archivos con esta. Alternativa descartada: esperar; depende de un permiso de la base que no es de esta sesión.

**D3 · La maqueta de Nuevo registro no trae IA, favoritos, transferencia ni divisa** → manda su orden y su estilo, y se conserva todo lo que la hoja ya hace.
Por qué: el encargo prohíbe cambiar lo que hace cada acción. Alternativa descartada: quitar lo que la maqueta no dibuja.

**D4 · Las reglas de la hoja y de la búsqueda viven en `app.css`, fuera de `toca:`** → se toca ese archivo: las de la hoja pasan a `apuntar.css`, las de la búsqueda se ajustan ahí, y sale `.resumen`, que la pieza 5 dejó para esta.
Por qué: pisarlas desde otro archivo dejaba dos verdades. Alternativa descartada: sobrescribir con más peso. Nadie más lo tenía abierto.

**D5 · Búsqueda sin resultados** → la Gota lo dice y ya no se ofrece «Ver todos los registros con…», que abría una lista vacía. Si la búsqueda falla, la opción sigue.
Por qué: ya se buscó en todo el tiempo. Alternativa descartada: dejar un botón que no lleva a nada.

**D6 · Problemas en otras pantallas** → se anotan con su captura; no se arreglan aquí.
Por qué: lo pide el encargo.
