Yala
# Agregar Flujo de caja de solo consulta a Yala web
---
card: YAL-812
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion, Yala/web-rediseno-11-reportes-comparativa
toca: webapp/src/client/app/FlujoDeCaja.tsx, webapp/src/client/app/flujo.css, webapp/src/worker/lecturas/flujo.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/flujo.ts, webapp/test/flujo.test.ts, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/navegacion.ts, tickets/done/2026-12-28-web-rediseno-12-reportes-flujo-de-caja.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 12 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Agregar a Reportes la vista Flujo de caja, de solo consulta: saldo al cierre de cada mes, real y estimado, el detalle del mes elegido paso a paso, real contra estimado por categoría y la tabla mes a mes.

Empieza por la prueba de que la proyección da lo mismo que en el iPhone. El plan ya se guarda en la nube (`cashflow_plans`, `cashflow_lines`, `cashflow_overrides`), pero la web todavía no lo lee: agrega la lectura y comprueba que los permisos actuales de la persona alcancen. Registra la lectura en `webapp/src/worker/rutas.ts`. Al tocar un mes se ve con cuánto empieza, qué entra, qué sale y con cuánto cierra. Si los permisos no alcanzan, consulta sin ampliar permisos por tu cuenta.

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
- Flujo de caja es solo de consulta: no agregues edición ni escritura, y no amplíes permisos.

## Cómo se sabe que está bien

- La pieza coincide con la versión 2 aprobada, sin textos superpuestos ni cortados.
- Capturas de antes y después en claro y oscuro a 1440, 900 y 390 px. Usa el arnés local, sin staging: ~/Claude/entregas/Yala--maquetas-rediseno-app-web/arnes/ en la Max (si trabajas en otra máquina, usa las pruebas web locales del repo).
- Las pruebas de esta pieza están en verde: en `webapp/`, corre las pruebas de vitest correspondientes, `webapp/test/base-visual.test.ts` y la comprobación de tipos (`npm run typecheck`); usa Playwright web si aplica.
- Commits y PR sin firma de IA.
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-12-reportes-flujo-de-caja.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR. D1 es vital y queda para Jürgen.

**D1 · ¿Alcanzan los permisos de la web para leer el plan?** → No. SIN RESOLVER: la decide Jürgen.
Medido el 2026-12-28 en el catálogo de producción y de staging: `yala_mcp_reader` y `yala_web` no tienen `SELECT` en `cashflow_plans`, `cashflow_lines` ni `cashflow_overrides`, y esas tablas no tienen la política `mcp_reader_select_own`. No se amplió nada. El trabajo queda en un PR borrador.

**D2 · ¿Qué se ve mientras no haya permiso?** → `/api/flujo-de-caja` contesta `disponible: false` y la pantalla lo dice.
Por qué: es lo que hizo Metas (`lecturas/metas.ts`). Alternativa descartada: un error de carga, que invita a reintentar algo que no va a cambiar.

**D3 · Tamaño: ¿una pieza o tres?** → Una. El motor, la lectura y la pantalla van en este PR.
Por qué: la pantalla sin el motor no enseña nada, y el motor sin la pantalla no se puede revisar. Alternativa descartada: los tres lotes de `brechas-para-encolar.md`.

**D4 · ¿Cómo se prueba que da lo mismo que el iPhone?** → Un golden: escenarios escritos como filas de la nube, calculados por el código de producción de la app (`CashFlowPlanViewModel` y `CashFlowProjectionCalculator`), que el TypeScript tiene que repetir.
Por qué: es el mecanismo de `MCPAppParityGoldenTests` y `WebGroupsParityGoldenTests`. Añade un fichero de prueba en `YalaTests/MCP/`, fuera del `toca:`; no toca la app. Alternativa descartada: copiar a mano los números de los tests de Swift, que no detecta un cambio futuro.

**D5 · ¿Dónde vive el motor?** → `webapp/src/worker/lecturas/flujoCalculo.ts` (puro) y `flujo.ts` (lee y arma la respuesta).
Por qué: el patrón de `cuotas` y `saludFinanciera`. Alternativa descartada: todo en `flujo.ts`, más de mil líneas.

**D6 · ¿Qué ruta?** → `/api/flujo-de-caja`.
Por qué: `/api/estadisticas/flujo` ya es el recorrido del dinero. Alternativa descartada: reutilizar ese nombre.

**D7 · Préstamos con personas** → No entran; se dice en el PR.
Por qué: la app guarda la marca «es un préstamo» solo en el teléfono y no la sube a la nube (`shared-core/src/logic/groups.ts`). Quien tenga préstamos abiertos con fecha verá en la web un cierre distinto. Alternativa descartada: adivinarlos.

**D8 · El botón «Ajustar mi plan» de la maqueta** → No va.
Por qué: el encargo pide solo consulta. En su lugar, cuando no hay plan, la pantalla dice que se crea en el iPhone.

**D9 · El mes elegido** → Tinte suave, no el índigo relleno de la maqueta.
Por qué: decisión fija «el índigo relleno es solo para la acción».

**D10 · Lo que mueve el saldo sin ser ingreso ni gasto** → Una línea más en la cascada, «Otros movimientos», con sus motivos.
Por qué: sin ella, «empezaste + entró − salió» no da «terminas» si hubo transferencias, ajustes, grupos o cambio de moneda. El iPhone también la enseña. Alternativa descartada: callarlo.
