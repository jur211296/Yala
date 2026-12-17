Yala
# Yala web: Metas de ahorro en Planificación
---
card: YAL-540
toca: webapp/src/client/app/Metas.tsx, webapp/src/client/app/metas.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/icons.tsx, webapp/src/worker/lecturas/metas.ts, webapp/src/worker/lecturas/metasCalculo.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/metas.ts, webapp/test/metas.test.ts, webapp/supabase/web4_01_metas_lectura.sql, webapp/supabase/web4_01_rollback.sql, tickets/backlog/2026-12-16-web-app-metas.md, tickets/done/2026-12-16-web-app-metas.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-cuotas-prestamos-y-ventas
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 13 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Metas es el cuarto apartado de Planificación en la 2.4 y en la web no existe.

Dependencias: Yala/web-app-cuotas-prestamos-y-ventas. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** Sí: `web4_01`, lo aplica Dan (staging y producción). Este lote lleva SQL: escribe el archivo y su marcha atrás, NO lo apliques; lo aplica Dan. Sin aplicarlo, la web sigue funcionando. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/Metas24`, `Yala/App/Logic/Metas24/MetasCalculo.swift`, `Yala/App/Logic/Metas24/MetasEntradas.swift`, `qa/cloud/metas_2_4_tables.sql`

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
- Segmento «Metas», en lectura: lo que llevas, lo que hay sin asignar, cada meta con su barra y cuándo llegas, y las cumplidas.
- Detalle de una meta: cuánto necesitas al mes, de qué cuentas sale y sus movimientos.
- Archivo SQL `web4_01_metas_lectura.sql` y su marcha atrás: permiso de lectura de `savings_goals` para `yala_mcp_reader` con filas propias. **No se aplica en la sesión: lo aplica Dan.**
- Mientras el permiso no esté, el segmento dice que aún no está disponible y el resto de Planificación sigue funcionando.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Casos de `MetasCalculoTests` y `MetasEntradasTests` pasados a vitest con los mismos céntimos.
- Con la tabla sin permiso (42501), Planificación carga igual.
- El SQL es idempotente, no da escritura y su marcha atrás deja los permisos como estaban.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-metas.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · ¿Cabe en un PR?** → Sí. Unos 14 ficheros del `toca:`, todos de la web; la lógica es un port puro.
Por qué: el molde de Cuotas (mismo tamaño) entró en uno. Alternativa descartada: partir cálculo y pantalla, sin beneficio.

**D1 · ¿Dónde vive Metas?** → Cuarto chip de Planificación, `/metas` y detalle en `/metas/<id>`, ícono de diana.
Por qué: es como la app 2.4. Alternativa descartada: sección propia en la barra, que la app no tiene.

**D2 · ¿Cuántas lecturas?** → Una, `/api/metas`, con barras, cuentas y movimientos de cada meta dentro.
Por qué: abrir el detalle no espera a la red (molde de Cuotas). Alternativa descartada: `/api/metas/detalle`.

**D3 · ¿Qué pasa sin el permiso?** → `savings_goals` con 403 (42501) o 404 (tabla sin crear) da 200 con
`disponible: false`; el chip dice que aún no está en la web. Otro error, 503 con «Reintentar».
Por qué: el encargo pide que Planificación cargue igual; Presupuestos, Pagos y Cuotas no tocan esa tabla.

**D4 · ¿Y si faltan `annual_yield_rate` o `meta_ref`?** → Se lee sin ellos y se avisa al pie: sin TREA, sin interés en
el «llegas en»; sin `meta_ref`, sin «Usar» y el interés registrado cuenta como ingreso.
Por qué: «si falta una columna, el resto carga». Alternativa descartada: fallar la pantalla entera.

**D5 · ¿Cuánto se porta?** → `MetasCalculo` y `MetasEntradas` enteros, con todos los casos de sus tests.
Por qué: el criterio pide sus casos con los mismos céntimos. Alternativa descartada: solo lo que pinta la lista.

**D6 · ¿Qué son «sus movimientos»?** → Lo que decidió la persona (Agregar, Retirar, Usar, la baja, el interés) y, por
mes, lo que la meta recibió de lo que entró. Más reciente arriba.
Por qué: la app no tiene esa lista; así se ve de dónde sale cada sol. Alternativa descartada: solo los manuales, que deja
vacía una meta que se llena sola.

**D7 · ¿Los avisos de «Repartir» y «¿De qué meta salen?»?** → Se enseñan sin botón; el pie remite al iPhone.
Por qué: la web no escribe.

**D8 · ¿Qué da el SQL `web4_01`?** → `SELECT` de `savings_goals` a `yala_mcp_reader` con la política
`mcp_reader_select_own` (filas propias), como las otras nueve tablas; aborta si la tabla no existe. Rollback: quita la
política y el `SELECT`. No se aplica: lo aplica Dan.
Por qué: el encargo lo pide así. Alternativa descartada: limitarlo al cliente web (`yala_is_web_reader`), que el encargo
no pide y el conector también leerá metas.

**D9 · Textos.** → Los de `Metas24.strings` en los 16 idiomas; solo son de la web «aún no disponible», el pie, el rótulo
«Movimientos», «De lo que entró» y «Salió de la cuenta» (la baja).
