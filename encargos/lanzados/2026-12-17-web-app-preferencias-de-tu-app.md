Yala
# Yala web: respeta cómo tienes configurada tu app
---
card: YAL-538
toca: webapp/src/client/app/preferencias.ts, webapp/src/client/app/format.ts, webapp/src/client/app/Monto.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/worker/lecturas/preferencias.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/preferencias.ts, webapp/test/preferencias.test.ts, tickets/backlog/2026-12-16-web-app-preferencias-de-tu-app.md, tickets/done/2026-12-16-web-app-preferencias-de-tu-app.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-lo-roto-y-base, Yala/web-app-registros-filtros-y-busqueda, Yala/web-app-estadisticas-periodos-y-categorias
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 11 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Si en el iPhone quitaste los decimales, escondiste secciones del Panel o usas «Solo gastos», la web lo ignora. Esas preferencias ya están en la nube y la web ya puede leerlas.

Dependencias: Yala/web-app-lo-roto-y-base, Yala/web-app-registros-filtros-y-busqueda, Yala/web-app-estadisticas-periodos-y-categorias. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/Services/CloudSync/PreferenceMergeLogic.swift`, `Yala/App/Services/AppPreferences.swift`, `Yala/Utils/CurrencyFormattingHelper.swift`, `Yala/App/Models/WidgetType+PanelSection.swift`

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
- Ruta `/api/preferencias` con lo que ya sincroniza la app (`PrefSyncKey`): decimales, formato de divisa (código o símbolo), mostrar variaciones, período por defecto, primer día de semana, solo gastos, íconos de color, secciones ocultas y su orden, divisas secundarias y perfil (ícono y estilo).
- Importes con los decimales y el formato elegidos en toda la web, y miles desde cuatro cifras en todos los idiomas, como la app.
- Panel con las secciones en el orden de la app y sin las ocultas.
- «Solo gastos»: sin ingresos ni «Te queda»; el Panel abre con lo gastado.
- Avatar y tarjeta de perfil de la app en la barra y en Ajustes.
- «Solo lectura»: en Ajustes se dice que se cambian en el iPhone.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Con `decimalPlaces = 0`, ninguna pantalla enseña decimales; el CSV sigue con dos.
- Con «Solo gastos», ninguna pantalla enseña ingresos.
- Sin preferencias guardadas, la web se ve igual que hoy.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-preferencias-de-tu-app.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass nocturno)

1. **Qué devuelve la ruta.** `/api/preferencias` (nube completa) lee de `user_preferences` decimales, formato de divisa, variaciones, período por defecto, primer día, solo gastos, íconos de color, secciones del Panel (ocultas y orden, también las de Planificación y Distribución), divisas secundarias y perfil (ícono, estilo, nombre). Si falta la tabla o el permiso, contesta los valores por defecto: la web se ve como hoy.
2. **Decimales.** Se aplican a todos los importes de la web, registros sueltos incluidos, porque el criterio del encargo dice «ninguna pantalla enseña decimales». La app, en cambio, deja cada registro suelto en dos (`forceFullPrecision`): la diferencia se anota en el PR para que Jürgen decida.
3. **El CSV** sigue con dos (no pasa por `format.ts`).
4. **Miles desde cuatro cifras** en todos los idiomas (`useGrouping: "always"`), como `CurrencyFormattingHelper`.
5. **Código o símbolo.** Con «código», «PEN 1,000»; con símbolo, lo de hoy («S/»).
6. **Panel.** Sin preferencias del Panel guardadas, el orden de hoy. Con ellas: se ocultan las marcadas y se ordenan Últimos registros, Distribución y Planificación como la app; dentro de Planificación, pagos y presupuestos según su orden y ocultas. Tendencias, salud y herramientas no existen en la web: se ignoran.
7. **«Solo gastos».** Panel: «Gastos de <mes>» con lo gastado, sin «Tu dinero hoy» ni entradas/salidas, y Últimos registros sin ingresos. Registros: la consulta lleva `tipo=gasto` y el resumen solo salidas. Estadísticas: cifra = gastos, Tendencias solo gastos, Distribución forzada a gastos (el selector de lado se oculta con una regla de estilo que pinta Shell, porque `Distribucion.tsx` está fuera del toca). Pagos y Búsqueda quedan fuera del toca → «Encontrado».
8. **Variaciones apagadas.** Se ocultan las de Estadísticas (regla de estilo `.var`).
9. **Período por defecto.** Registros y Estadísticas arrancan en él si la dirección no trae otro. El Panel sigue en el mes (su período es del lote 16).
10. **Primer día de la semana.** Ya lo respeta el servidor (`calendarioDe`); no hay que tocar nada.
11. **Perfil.** Avatar (símbolo, emoji o iniciales con su color) en la barra y en Ajustes; en Ajustes, tarjeta de perfil con la plantilla de la app en degradado (sin dibujar los patrones). Nueva sección «Personalización», de solo lectura, con la nota de que se cambia en el iPhone.
12. **Parpadeo.** Shell espera a las preferencias (o a su fallo) antes de pintar el contenido.
