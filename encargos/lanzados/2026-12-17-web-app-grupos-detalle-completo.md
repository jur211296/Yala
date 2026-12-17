Yala
# Yala web: cada gasto de grupo con su reparto, buscar y leer bien en celular
---
card: YAL-537
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/grupos-detalle.css, webapp/src/client/app/api.ts, webapp/src/worker/groups.ts, webapp/src/client/i18n/areas/grupos.ts, webapp/test/grupos-detalle.test.ts, tickets/backlog/2026-12-16-web-app-grupos-detalle-completo.md, tickets/done/2026-12-16-web-app-grupos-detalle-completo.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-grupos-personas
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 10 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 1,5 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
Un gasto de grupo no se abre: no se sabe cuánto le tocó a cada uno. En el celular, «Por persona» corta las cifras.

Dependencias: Yala/web-app-grupos-personas. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Groups/GroupExpenseDetailSheet.swift`, `Yala/App/Views/Groups/GroupRecordsView.swift`, PR 1511 (búsqueda dentro de un grupo en iOS, abierto)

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
- Detalle de un gasto: quién pagó, cuánto le toca a cada persona, categoría, nota, fecha y si está saldado.
- Buscar dentro del grupo y gastos agrupados por día.
- «Por persona» en el celular: una fila por persona con el saldo a la derecha (cierra el ticket `2026-11-16-web-grupos-por-persona-corta-cifras-en-celular`).
- Archivados en una sección plegable con su contador.
- Avisos del grupo: archivado, pago por confirmar y quién tiene que confirmarlo.
- Pagos con su tipo: préstamo o pago de deuda.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- La suma de las partes es el importe del gasto.
- A 390 px ninguna cifra sale cortada, en los 16 idiomas.
- Buscar «hotel» encuentra el gasto por descripción y por nota.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-grupos-detalle-completo.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0

Sesión nocturna: cada decisión se contestó sola con el default sensato.

1. **Dependencia.** El PR de Personas (lote 7) entró en `2.4` el 17-dic a las 00:38 Lima: se parte de `origin/2.4` al día.
2. **Dónde se abre un gasto.** En una hoja, como un registro: tocar la fila la abre y Atrás la cierra (un paso del
   historial con el id del gasto en `history.state`, nunca en la dirección). Fuera de la hoja nada cambia.
3. **Qué trae la hoja.** Lo de `GroupExpenseDetailSheet`: importe y «descripción · fecha»; «Tu parte» con su frase
   («Le debes a X», «X te debe», «No participaste»); «Reparto» con su tipo (`GroupSplitLabelLogic.kind`, portado con sus
   tolerancias) y una fila por persona con lo que le toca y «Pagó S/ …» bajo quien pagó; categoría, nota y «Saldado».
   La cuenta personal enlazada no: la web no tiene el puente del iPhone.
4. **De dónde sale el reparto.** Del servidor (`webapp/src/worker/groups.ts`), con las partes que ya lee: las de un mismo
   miembro se suman y quien pagó sin parte sale con 0, como la app. La suma de las partes es el importe (test).
5. **Buscar.** En la pestaña Gastos, un campo que filtra en la página por descripción, nota, categoría y quien pagó, sin
   mayúsculas ni tildes. El texto no va en la dirección. Gastos agrupados por día con su cabecera.
6. **«Por persona».** Fila por persona: en el celular (menos de 600 px) nombre y saldo arriba, «Pagó · Le toca» debajo;
   en ancho, la tabla de siempre. Cierra el ticket `2026-11-16-web-grupos-por-persona-corta-cifras-en-celular`, que se
   mueve a `done/` en este PR aunque no esté en el `toca:` (lo pide el encargo).
7. **Archivados.** Sección plegable al final de la lista con «Ver archivados (n)» / «Ocultar archivados» de la app; se
   despliega sola si el grupo abierto es uno archivado.
8. **Avisos del grupo.** Arriba del detalle: «Grupo archivado» (con «Solo un administrador puede desarchivarlo.» si no
   administras, y una línea de la web si administras); y por cada pago sin confirmar, quién lo confirma — quien recibe,
   como `SettlementSaldar23Logic`: «Falta que X lo confirme», o «X dice que te pagó S/ …» si eres tú.
9. **Pagos con su tipo.** «Préstamo» / «Pago» con «X le prestó a Y» / «X le pagó a Y», de `is_loan`.
10. **Textos.** En `i18n/areas/grupos.ts`, nuevo, con los 16 idiomas: los de la app tal cual (claves citadas en el archivo)
    y solo dos nuevos de la web: la línea del administrador («Puedes desarchivarlo desde tu iPhone») y «Confírmalo desde tu
    iPhone». «Buscar» y «Sin resultados» ya existen en la app.
