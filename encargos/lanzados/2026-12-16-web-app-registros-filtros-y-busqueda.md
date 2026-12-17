Yala
# Yala web: filtrar y buscar Registros como en la app
---
card: YAL-530
toca: webapp/src/client/app/Registros.tsx, webapp/src/client/app/RegistrosFiltros.tsx, webapp/src/client/app/registros-filtros.css, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/api.ts, webapp/src/worker/lecturas/periodos.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/registros.ts, webapp/test/registros-filtros.test.ts, webapp/test/fakes.ts, tickets/backlog/2026-12-16-web-app-registros-filtros-y-busqueda.md, tickets/done/2026-12-16-web-app-registros-filtros-y-busqueda.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-direcciones-foco-y-contraste
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 3 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Registros solo deja elegir tres períodos, una cuenta y una categoría, y busca solo en la nota. En la app hay nueve períodos y diez filtros.

Dependencias: Yala/web-app-direcciones-foco-y-contraste. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Records/RecordsFiltersView.swift`, `Yala/App/Models/SharedModels.swift (DetailPeriod)`, `Yala/App/Views/Search/GlobalSearchView.swift`, `YalaTests/RecordsFiltersViewModelTests.swift`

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
- Los 9 períodos de la app: esta semana, últimos 7 y 30 días, este mes, mes pasado, este año, año pasado, todo y rango propio, con flechas para ir al anterior y al siguiente. Un módulo `worker/lecturas/periodos.ts` que reutilizarán Estadísticas y los demás lotes, con la zona y el primer día de semana guardados.
- Hoja de filtros: varias cuentas, categorías y subcategorías, etiquetas, tipo (gasto, ingreso, transferencia), necesidad, divisa, importe (mayor, menor, entre), nota, y modo incluir o excluir. Chips con lo aplicado y «Limpiar».
- Buscar en nota, categoría, subcategoría, cuenta, etiqueta e importe, también desde ⌘K.
- «Te queda» y el total de cada día con los filtros puestos (hoy el resumen desaparece al filtrar).
- Filtrar por identificador y no por nombre: dos cuentas o categorías con el mismo nombre no se mezclan. Las archivadas se pueden elegir.
- Búsquedas recientes, guardadas solo en este navegador.
- Arreglo: abrir una subcategoría desde ⌘K filtra la lista, pero el selector dice «Todas las categorías».

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Cada filtro tiene su prueba contra el PostgREST falso, y la combinación de tres filtros también.
- Los límites de los 9 períodos coinciden con los casos de `DetailPeriod` en los tests de Swift, incluido el día 1 a medianoche.
- Con un filtro puesto, «Te queda» es la suma de lo que se ve.
- Exportar CSV respeta los filtros nuevos.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-registros-filtros-y-busqueda.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.
