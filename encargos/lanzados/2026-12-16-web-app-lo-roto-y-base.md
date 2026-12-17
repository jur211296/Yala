Yala
# Yala web: nada se queda colgado ni enseña cifras viejas
---
card: YAL-528
toca: webapp/src/client/app/Shell.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/importe.ts, webapp/src/client/i18n/areas/comun.ts, webapp/src/worker/rutas.ts, webapp/src/worker/app.ts, webapp/test/idiomas.test.ts, webapp/test/arreglos.test.ts, tickets/backlog/2026-12-16-web-app-lo-roto-y-base.md, tickets/done/2026-12-16-web-app-lo-roto-y-base.md
cierre: cierra-sola
esfuerzo: high
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 1 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Hoy la Bandeja se queda cargando para siempre si falla la red, Estadísticas puede enseñar las cifras de otro período y el Panel no se actualiza hasta recargar la página. Son los fallos que confunden a cualquiera, y el lote deja además la base para que los demás lotes no choquen.

No depende de ningún otro lote.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Inbox/InboxView.swift`, `Yala/App/Logic/FrescuraAlVolver`

### Reglas comunes a todos los lotes de la web
- Base `origin/2.4`, rama y PR en auto-merge. Cada lote nace cuando su dependencia ya entró en `2.4`.
- **Solo lectura.** Ningún lote escribe en la sincronización ni añade operaciones de escritura. Crear y editar sigue en el iPhone, y la pantalla lo dice.
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/` y `qa/` se leen y se importan; no se cambian. Un cálculo que falte se porta en `webapp/src/worker/lecturas/`. El núcleo ya exporta casi todo: `loadLookup`, `loadTxInRange`, `loadRates`, `summarize`, `distribution`, `statsPeriods`, `budgetPeriod`, `paymentDatesInMonth`, `convertOn`.
- **Paridad:** los casos salen de los tests de Swift que se citan, con los mismos números. Si una cifra no se puede igualar, se dice en el PR.
- Textos en los 16 idiomas, en el archivo de área que crea el lote 1. El vocabulario es el de la app: buscar la clave en `Yala/**/*.lproj` antes de inventar un texto.
- Sin dependencias nuevas. Gráficas en SVG propio, con tabla equivalente para lectores de pantalla.
- Cada pantalla nueva trae vacío, carga y error con «Reintentar», y se mira en claro y oscuro a 390, 820 y 1280 px.
- Importes y textos buscados nunca van en la dirección ni en el título de la pestaña.
- Si falta una columna o un permiso en la nube, el resto de la pantalla carga.
- Verificar con `npm run typecheck`, `npm test` y `npx vite build` en `webapp/`. El trabajo `webapp` del CI no es requisito para mergear: si no se corre en local, un rojo entra.
- Capturas con el servidor de ejemplo de `docs/web-app/parecida-a-la-app/herramientas/`, copiado al scratchpad. Está fuera del `toca:`: no se commitea ahí.
- Sin simulador, sin cuentas reales y sin desplegar.

## Qué se pide
- Bandeja: si `/api/bandeja` falla, decirlo y ofrecer «Reintentar» (hoy el esqueleto no se va nunca: `Shell.tsx`, `loadBandeja`). Si hay más de 200 pendientes, decirlo.
- Registros: «Reintentar» al fallar la carga y al fallar «Cargar más», sin perder lo ya cargado.
- Estadísticas: descartar la respuesta de un período que ya no es el elegido (carrera reproducida: con «Este año» elegido salía la cifra del mes pasado).
- Panel, Bandeja y la sección abierta: volver a pedir los datos al volver a la pestaña del navegador (máximo una vez por minuto) y al volver al Panel desde otra sección.
- Grupos: tras guardar un gasto o un pago, recargar también la lista y la cabecera (hoy solo se recarga el detalle). La nota al pie de la lista usa `grp.notaEscribe` si la web puede escribir (cierra el ticket `2026-11-16-web-grupos-nota-lista-dice-usa-tu-iphone`).
- Importes: `parseAmount` pasa a `importe.ts` y rechaza o interpreta bien lo que hoy guarda mal: «0,125» se guarda como 125, «5+5» como 55 y «-20» como 20.
- Nuevo registro: si el Panel aún no cargó o falló, pedir las cuentas al abrir (hoy el selector sale vacío y la divisa cae en soles).
- Ajustes: mensaje propio si falla cerrar una sesión (hoy dice «No se pudo cargar») y no repetir el correo como nombre.
- Avisos del servidor que hoy se tragan: `avisos` e `incompleto` de Panel, Presupuestos y Pagos, en una línea al pie.
- Base para los demás lotes: (a) textos por área en `i18n/areas/<área>.ts`, un solo archivo con los 16 idiomas que no compila si falta uno, y `idiomas.test.ts` los recorre; (b) `worker/rutas.ts`, un registro de rutas de lectura que `app.ts` consulta, para que cada lote añada una línea; (c) cada vista nueva importa su propio `.css`.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Con cada ruta `/api/*` devolviendo 503, ninguna pantalla se queda en esqueleto: todas ofrecen reintentar.
- Prueba que falla sin el arreglo: dos períodos pedidos seguidos, el primero llega tarde, y manda el último.
- Tras guardar un gasto de grupo, la tarjeta de la lista y la cabecera cambian sin recargar.
- Tabla de casos de importes en la prueba: «1.234,50», «1,234.50», «0,125», «12.345», «-20», «5+5».
- `npm run typecheck` y `npm test` en verde; `areas/comun.ts` con los 16 idiomas.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-lo-roto-y-base.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.
