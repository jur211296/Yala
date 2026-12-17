Yala
# Yala web: abrir un presupuesto y ver en qué se fue
---
card: YAL-536
toca: webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/presupuestos.css, webapp/src/worker/lecturas/presupuestos.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/presupuestos.ts, webapp/test/presupuestos-detalle.test.ts, tickets/backlog/2026-12-16-web-app-presupuestos-detalle.md, tickets/done/2026-12-16-web-app-presupuestos-detalle.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-direcciones-foco-y-contraste
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 9 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Un presupuesto es una tarjeta que no se abre: no se ve qué registros lo componen ni cómo fue el mes pasado.

Dependencias: Yala/web-app-direcciones-foco-y-contraste. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/BudgetDetailView.swift`, `Yala/App/Views/Planning/BudgetChartsView.swift`, `Yala/App/ViewModels/BudgetsViewModel.swift`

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
- Detalle: gastado, límite, lo que queda por día, línea acumulada del período, desglose por subcategoría y sus registros.
- Períodos anteriores con el selector de la app.
- Gráficas de presupuestos: gastado frente a límite por período.
- Orden y favoritos de la app (`is_favorite`, `favorite_order`) y límite por regla (`limit_rule`).
- Qué cuenta en el presupuesto: cuentas, categorías, etiquetas y si incluye compartidos.
- «Último día» y «Cerrado» con la zona guardada de la persona, no la del navegador.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- La suma del desglose es lo gastado de la tarjeta.
- El período anterior coincide con `budgetPeriod` del núcleo aplicado a esa fecha.
- Con el navegador en otra zona horaria, la etiqueta de días coincide con `dias_restantes`.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-presupuestos-detalle.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, sesión nocturna)

1. **Lecturas**: `/api/presupuestos` mantiene su forma y suma `hoy`, `favorito`, `orden_favorito` y `regla`; ruta nueva `/api/presupuestos/detalle?id=&desplazamiento=`. Recomendado y tomado.
2. **Qué registros cuentan lo decide el núcleo**: cada registro del período pasa por `budgetStatuses` del núcleo; la web no reescribe el filtro (cuentas, subcategorías, etiquetas, necesidades, compartidos).
3. **Desglose por subcategoría**: los céntimos se reparten por mayor resto, así la suma es exactamente lo gastado de la tarjeta.
4. **Períodos anteriores**: selector ‹ › dentro del detalle, con los rótulos de la app («Este mes», «Mes pasado»…), de 60 períodos atrás a 12 adelante; el «único» no tiene selector, como en la app. El período no va en la dirección (`navegacion.ts` no está en el `toca:`); el detalle sí, `/presupuestos/<id>`, en una hoja.
5. **Gráficas**: historial de 6 períodos que termina en el elegido (gastado frente a límite, tocar una barra la elige) y la línea acumulada del período; las dos con tabla para lectores de pantalla.
6. **Límite por regla** (`limit_rule`): se lee y se dice («Según lo que ganas, 20 %»), pero la cifra sigue siendo el monto escrito, con un aviso. El cálculo de la regla depende de la proyección del Flujo de caja, que no está portada: paridad pendiente, se dice en el PR.
7. **Favoritos y orden**: estrella en la tarjeta y la lista ordenada por nombre dentro de cada sección, como `BudgetsViewModel` (antes, por porcentaje). El Panel ya ordena por su cuenta.
8. **Zona**: «Último día» y «Cerrado» con el `hoy` que manda el servidor en la zona guardada, nunca con el reloj del navegador.
9. **Columnas que pueden faltar** (favoritos, regla): lecturas aparte; si fallan, la pantalla sale sin ellas.
10. **Registros del detalle**: hasta 200, del más reciente al más antiguo; si hay más, se dice.
