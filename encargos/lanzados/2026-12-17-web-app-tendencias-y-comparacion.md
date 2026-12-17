Yala
# Yala web: Tendencias con saldo, agrupación y comparación
---
card: YAL-539
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/estadisticas/Grafica.tsx, webapp/src/client/app/estadisticas/tendencias.css, webapp/src/worker/lecturas/tendencias.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/tendencias.ts, webapp/test/tendencias.test.ts, tickets/backlog/2026-12-16-web-app-tendencias-y-comparacion.md, tickets/done/2026-12-16-web-app-tendencias-y-comparacion.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-estadisticas-periodos-y-categorias
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 12 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Tendencias es una gráfica fija de seis meses. En la app se ve el saldo en el tiempo, se agrupa y se compara con el período anterior.

Dependencias: Yala/web-app-estadisticas-periodos-y-categorias. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Statistics/TrendsTabView.swift`, `Yala/App/Logic/Calculators/BalanceTrendCalculator.swift`, `Yala/App/Logic/Calculators/WeekdaySpendingCalculator.swift`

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
- Entradas, salidas y saldo en el tiempo, agrupados por día, semana, mes o año según el período.
- Comparación con el período anterior en la misma gráfica.
- Total, por cuenta y por divisa.
- Gasto por día de la semana.
- Gráficas SVG propias, sin dependencia nueva, con tabla equivalente para lectores de pantalla y cifras al pasar o tocar.
- En el celular, entradas y salidas de cada mes sin cortar (hoy salen con «…»).

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Casos de `BalanceTrendCalculatorTests` y `WeekdaySpendingCalculatorTests` pasados a vitest.
- Las barras de un período suman lo mismo que Resumen.
- A 390 px no hay texto cortado.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-tendencias-y-comparacion.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0

Decidido por la sesión (nocturna, sin nadie delante). Medido contra `origin/2.4` del 17-dic: la dependencia (Estadísticas
con períodos y categorías) ya entró.

1. **Ruta nueva, no cambiar `/api/estadisticas`.** `tipos.ts`, `api.ts` y los tests que fijan los seis meses están
   fuera del `toca:`. Tendencias pide `/api/estadisticas/tendencias` con el mismo período y los mismos filtros; el campo
   `tendencias` de seis meses sigue en la respuesta vieja, sin uso en pantalla (queda en «Encontrado»).
2. **Agrupación = la de «Entradas y salidas» de la app** (`StatisticsChartGranularityLogic.cashFlowGrouping`): por día
   en semana, 7 días, mes, mes pasado y 30 días; por mes en año, año pasado, todo y rango; por año si los datos del
   período cubren más de tres años. Por semana no la usa ninguna rama de la app hoy: se porta igual (el algoritmo la tiene).
3. **Saldo = acumulado del período** (`BalanceTrendCalculator`: suma corrida de entradas − salidas con los huecos
   rellenos), no el saldo de las cuentas.
4. **Las barras siguen la regla de Resumen** (`filasDe`, la de `summarize`): suman lo mismo que Resumen. Diferencia a
   propósito con `BalanceTrendCalculator`: allí un movimiento sin categoría no cuenta; aquí cuenta por su signo, como
   en el resto de Estadísticas de la app desde el 23-oct. El caso de su test se porta con esa diferencia dicha.
5. **Comparación**: el período anterior es el de Resumen (`anteriorA`, hasta el día equivalente a hoy). En la gráfica
   de tendencia, línea punteada con «Ver el … anterior», como la app; los totales llevan su variación. «Todo» no compara.
6. **Por cuenta**: una tarjeta con varias divisas va entera, convertida a la divisa principal (el «Por tarjeta» por
   defecto de la app). **Por divisa**: cada divisa en la suya, con su importe nativo.
7. **Gasto por día de la semana**: `WeekdaySpendingCalculator` + `WeekdayDataSufficiency` (espera de 4 semanas de
   historia contadas desde el primer registro, período corto, día más caro con sus tres frases). Ordenado por el primer
   día de la semana de la app.
8. **Gráficas en SVG propio** (`Grafica.tsx`), con tabla oculta para lectores de pantalla y cifra al pasar o tocar.
9. **En el celular, la lista de cada tramo con entradas y salidas en líneas que se parten**, sin «…».
10. Textos: todos de la app (`stats.l11*`, `finde23.stats.weekday.*`, `cashFlowViewType.*`, `trendType.balance`,
    `statistics.previousPeriod`, `export.period`); ninguno inventado.
