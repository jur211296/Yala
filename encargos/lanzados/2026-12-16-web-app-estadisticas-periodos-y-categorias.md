Yala
# Yala web: Estadísticas con todos los períodos, subcategorías y filtros
---
card: YAL-531
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Distribucion.tsx, webapp/src/client/app/estadisticas/DetalleCategoria.tsx, webapp/src/client/app/estadisticas/estadisticas.css, webapp/src/client/app/estadisticas/tipos.ts, webapp/src/client/app/Panel.tsx, webapp/src/worker/lecturas/estadisticas.ts, webapp/src/worker/lecturas/hormiga.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/estadisticas.ts, webapp/test/estadisticas-categorias.test.ts, tickets/backlog/2026-12-16-web-app-estadisticas-periodos-y-categorias.md, tickets/done/2026-12-16-web-app-estadisticas-periodos-y-categorias.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-registros-filtros-y-busqueda
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 4 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Estadísticas ofrece tres períodos y no deja tocar nada: no se sabe qué hay dentro de una categoría.

Dependencias: Yala/web-app-registros-filtros-y-busqueda. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Statistics/CategoriesTabView.swift`, `Yala/App/Views/Statistics/StatisticsCategoryDetailView.swift`, `Yala/App/Logic/Calculators/TopSubcategoriesCalculator.swift`, `Yala/App/Logic/Calculators/TagSpendingCalculator.swift`, `Yala/App/Logic/Calculators/AntExpensesCalculator.swift`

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
- Los 9 períodos, en Resumen y Distribución, con la comparación alineada de la app.
- Distribución por categoría, subcategoría, etiqueta y necesidad, con Gasto, Ingreso o los dos.
- Tocar una categoría abre su detalle: total, variación, subcategorías y sus registros.
- Filtros por cuenta, etiqueta y necesidad; «Ver solo» y «Ocultar» una categoría.
- Gastos hormiga en Resumen (solo el cálculo por reglas, sin IA).
- Misma «Distribución» en el Panel y aquí: hoy el Panel deja fuera «Sin categoría» y Estadísticas la cuenta.
- El aviso «aproximado» de Tendencias sale de sus propios meses, no del período elegido.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Casos de `TopSubcategoriesCalculatorTests`, `TagSpendingCalculatorTests` y `AntExpensesCalculatorTests` pasados a vitest con los mismos números.
- La suma de las subcategorías de una categoría es el total de la categoría.
- Con devoluciones, el donut no pasa del 100 %.
- Un período sin datos enseña el vacío, no un error.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-estadisticas-periodos-y-categorias.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.
