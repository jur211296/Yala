Yala
# Yala web: Atrás, enlaces y teclado funcionan en todas las pantallas
---
card: YAL-529
toca: webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Hoja.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app.css, webapp/src/client/styles.css, webapp/src/client/i18n/areas/navegacion.ts, webapp/test/navegacion.test.ts, webapp/test/hoja.test.ts, tickets/backlog/2026-12-16-web-app-direcciones-foco-y-contraste.md, tickets/done/2026-12-16-web-app-direcciones-foco-y-contraste.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-lo-roto-y-base
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 2 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Dentro de un grupo en el celular, «Atrás» te saca de Grupos en vez de volver a la lista. Nada que abras tiene enlace propio y todas las pestañas del navegador se llaman «Yala». Los lotes que siguen abren detalles nuevos: necesitan esto antes.

Dependencias: Yala/web-app-lo-roto-y-base. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Models/AppRouter.swift`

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
- Direcciones con detalle: `/grupos/<id>`, `/registros/<id>`, `/presupuestos/<id>`, `/pagos/<id>`, y los filtros y la pestaña en la dirección. Nunca un importe ni un texto buscado.
- Atrás y Adelante cierran y abren el detalle y las hojas; recargar deja en el mismo sitio. Desde ⌘K, cerrar un detalle vuelve a los resultados.
- Título de la pestaña por sección («Registros · Yala»), sin importes.
- Componente único `Hoja.tsx` para todas las hojas: encierra el foco (hoy se escapa tras el sexto tabulador), bloquea el scroll de detrás, Esc cierra solo la de arriba y el foco vuelve al botón que la abrió.
- Celular con teclado abierto: la ✕ de «Nuevo registro» queda a la vista (cierra el ticket `2026-11-16-web-nuevo-registro-con-teclado-esconde-la-x`).
- Contraste AA en lo que axe marcó: píldoras de etiqueta y origen (4,39), «Administra» (3,85), símbolo de divisa pequeño (3,16 y 3,63), pestaña activa del celular (3,66), variación en oscuro (3,56) y «Cerrar» en oscuro (3,71). Carrusel de cuentas alcanzable con el teclado.
- Enlace «Saltar al contenido» y aviso de cambio de sección para lectores de pantalla.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Recorrido automático: Panel → Grupos → un grupo → Atrás vuelve a la lista de grupos.
- Con una hoja abierta, 20 tabuladores no sacan el foco de ella.
- axe (WCAG 2 A y AA) sin fallos graves en las 15 pantallas, en claro y oscuro, a 390, 820 y 1280 px.
- Las direcciones de hoy siguen abriendo lo mismo (`navegacion.test.ts`).

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-direcciones-foco-y-contraste.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.
