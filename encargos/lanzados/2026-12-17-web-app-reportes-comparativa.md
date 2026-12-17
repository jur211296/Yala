Yala
# Yala web: Reportes con la Comparativa
---
card: YAL-546
toca: webapp/src/client/app/Reportes.tsx, webapp/src/client/app/reportes.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/icons.tsx, webapp/src/worker/lecturas/comparativa.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/reportes.ts, webapp/test/comparativa.test.ts, webapp/test/navegacion.test.ts, tickets/backlog/2026-12-16-web-app-reportes-comparativa.md, tickets/done/2026-12-16-web-app-reportes-comparativa.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-registros-filtros-y-busqueda
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 19 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
La web no tiene Reportes. En una pantalla grande, la tabla comparativa es donde más luce.

Dependencias: Yala/web-app-registros-filtros-y-busqueda. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Reports/FinancialReportView.swift`, `Yala/App/Logic/Calculators/PivotTableCalculator.swift`, `Yala/App/Models/ReportModels.swift`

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
- Sección «Reportes» en la barra lateral y en «Más».
- Tabla comparativa: agrupar por tipo, categoría, subcategoría, etiqueta, cuenta, divisa y necesidad, con varios niveles y orden elegible.
- Contra el período anterior o el mismo del año pasado, con la diferencia en importe y en porcentaje.
- Resumen neto y descarga en CSV.
- Tabla con cabecera fija en escritorio; en el celular, filas plegables.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Casos de `PivotTableCalculatorTests` pasados a vitest.
- El total de la tabla es el de Estadísticas en el mismo período.
- La comparación usa el período alineado de `statsPeriods`.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-reportes-comparativa.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (semi, sin consulta): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → cabe en un PR: un cálculo en el Worker, una pantalla, su CSS, textos y dos tests (12 ficheros del `toca:`).
Por qué: el `toca:` ya está acotado a eso. Alternativa descartada: partir cálculo y pantalla, que dejaría una ruta sin uso.

**D1 · ¿Dónde se arma el árbol?** → en el Worker (`lecturas/comparativa.ts`), con los niveles en la consulta; la página vuelve a pedir al cambiarlos.
Por qué: el módulo importa el núcleo y la lectura de la nube; llevarlo al cliente metería esas dependencias en el bundle. Alternativa descartada: mandar los movimientos crudos y pivotar en el navegador (más datos en la red y el cálculo, duplicado).

**D2 · ¿Qué movimientos entran?** → los de `filasDe` de Estadísticas, con sus mismos filtros (`filtroDe`).
Por qué: el criterio pide que el total sea el de Estadísticas; reusando la misma pieza cuadra por construcción.

**D3 · Período con el que se compara** → «Con el período anterior» = `anteriorA` (el alineado, port de `statsPeriods`); «Con el año pasado» = mismos días un año antes. «Todo el tiempo» no compara. En «Este año» y «Año pasado» solo se ofrece el año, como la app.
Por qué: es lo que hace `PreviousPeriodHelper` en la app.

**D4 · `preparar` de `estadisticas.ts` es privada y ese fichero está fuera del `toca:`** → se copia en `comparativa.ts` con una nota que apunta a la original.
Por qué: el encargo prohíbe tocar fuera del `toca:`. Queda anotado en el PR como deuda (exportarla y borrar la copia).

**D5 · Etiqueta, divisa y necesidad debajo de «Ingresos»** → heredan el lado de su fila de arriba (se pintan en positivo).
Por qué: en la app salen siempre como gasto y un ingreso etiquetado se ve en negativo; es un fallo, no un criterio. Diferencia anotada en el código y en el PR.

**D6 · Agrupar por id o por nombre** → por id (la app agrupa por nombre).
Por qué: dos categorías con el mismo nombre no deben sumarse en una fila. Mismos números en todos los casos de `PivotTableCalculatorTests`.

**D7 · Tarjetas con varias divisas** → como la app por defecto («Por tarjeta»): la tarjeta es una fila; si mezcla divisas suma en la principal con «≈».
Por qué: es el default de `FinancialReportViewModel`. Sin el selector «Por línea» (no lo pide el encargo).

**D8 · «Solo gastos»** → la página manda `solo_gastos=1` y el Worker deja fuera los ingresos (neto incluido), como `transactionTypeFilter` de la app.

**D9 · Filtros de cuenta/etiqueta/necesidad en la pantalla** → no en este lote: la consulta los acepta (misma regla que Estadísticas) pero no hay hoja de filtros.
Por qué: el encargo no los pide; se añaden con la misma hoja si hace falta.

**D10 · Niveles elegibles** → «Ingresos y gastos» fijo y primero; los demás se agregan con «Desglosar», se reordenan con flechas (sin arrastrar) y se quitan. No se guardan entre visitas (la app tampoco), pero van en la dirección para que Atrás y recargar funcionen.

**D11 · Escritorio y celular** → la misma tabla: en escritorio con cabecera fija y todo desplegado; en el celular las filas con hijos empiezan plegadas y se abren con un toque, y la columna «anterior» se esconde (queda el cambio).

**D12 · CSV** → se descarga en el navegador con la tabla desplegada entera: nivel, nombre, período actual, anterior, cambio y %, con `csv.ts`. El nombre del archivo no lleva importes.

**D13 · Nombre en la barra lateral** → «Reportes» (`tab.reports`), con el título de la pantalla «Comparativa». Su texto vive en `i18n/areas/reportes.ts`, no en los 16 ficheros de idioma (fuera del `toca:`).
