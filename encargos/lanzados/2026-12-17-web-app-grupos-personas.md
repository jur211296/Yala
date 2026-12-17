Yala
# Yala web: «Personas» en Grupos, con lo que debes y te deben a cada una
---
card: YAL-534
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/app/personas.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/personas.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/personas.ts, webapp/test/personas.test.ts, webapp/test/fakes.ts, tickets/backlog/2026-12-16-web-app-grupos-personas.md, tickets/done/2026-12-16-web-app-grupos-personas.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-direcciones-foco-y-contraste
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 7 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
En la app, Compartido tiene «Grupos» y «Personas». La web no tiene Personas y, además, enseña a cada persona como si fuera un grupo más.

Dependencias: Yala/web-app-direcciones-foco-y-contraste. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Logic/Compartido/CompartidoPersonasLogic.swift`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift`, `Yala/App/Logic/Prestamos/PrestamosLogic.swift`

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
- Arreglo: un grupo marcado `is_person` sale de la lista de Grupos, como en la app.
- Segmentos «Grupos | Personas». Cada persona con su neto por divisa sumando todos los grupos, con deudas y liquidadas aparte.
- Misma identidad que la app: dos miembros son la misma persona solo por su cuenta, nunca por el nombre.
- Detalle de persona: neto, desglose por grupo, gastos y pagos con ella, y préstamos (`is_loan`, con su fecha acordada), en lectura.
- Saldar desde la persona usando el pago que la web ya sabe apuntar, grupo por grupo.
- Disponible también para las cuentas «solo Grupos».

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Casos de `CompartidoPersonasLogicTests` y `CompartidoPersonDetailLogicTests` pasados a vitest.
- La suma de los netos de las personas es la de la cabecera de Grupos.
- Con una persona y dos grupos, la lista de Grupos enseña dos.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-grupos-personas.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: 13 archivos y unas 2 h.
Por qué: es el tamaño del encargo. Alternativa descartada: partir lista y detalle, que comparten el mismo cálculo.

**D2 · ¿Dónde vive Personas?** → Sección nueva `/personas`, con `/personas/<id>`; marca Grupos en la navegación y la ven las cuentas «solo Grupos».
Por qué: es el molde de Planificación y Atrás funciona solo. Alternativa descartada: un parámetro en `/grupos`, que mezcla dos detalles.

**D3 · ¿Qué `<id>` lleva la dirección?** → Un resumen (SHA-256 recortado) de la clave de la persona.
Por qué: la clave contiene el identificador de cuenta de otra persona. Alternativa descartada: la clave tal cual.

**D4 · ¿Ruta nueva en el servidor?** → No. La lista va en `/api/grupos` y el detalle en `/api/grupos/detalle`; `rutas.ts` no se toca.
Por qué: lo de Grupos pide el token y su 503 propio, que viven en `app.ts`, fuera del `toca:`. Además se leen los grupos una vez y la suma cuadra siempre. Alternativa descartada: `/api/personas`.

**D5 · Archivados** → Cuentan en Personas y no en la cabecera, como en la app; si tienen deuda, la pantalla lo dice.
Por qué: paridad. Alternativa descartada: igualar las dos cifras quitándolos de Personas.

**D6 · ¿Quién es la misma persona sin cuenta de Yala?** → Quien comparte el identificador de iCloud (`_` + 32 hexadecimales en su clave de miembro). El resto, aparte.
Por qué: es la segunda regla de la app. Alternativa descartada: usar cualquier clave antigua, que podría juntar a dos personas.

**D7 · Saldar** → Un botón por grupo y divisa, con la hoja de siempre. Sin «Saldar todo».
Por qué: lo pide el encargo. Alternativa descartada: varios pagos de un toque, sin poder deshacer en la web.

**D8 · Préstamos** → Los abiertos, en lectura, con lo abonado, la fecha acordada y el resto del saldo. Los pagados quedan en Pagos con su marca.
Por qué: es lo que enseña la ficha de la app. Alternativa descartada: una sección de préstamos terminados.

**D9 · Ventas en cuotas con la persona** → No entran en la cifra; se dice en el PR.
Por qué: viven en la nube completa, no en Grupos, y ya salen en Cuotas. Alternativa descartada: cruzar las dos fuentes en este lote.

**D10 · Estadísticas de la persona** → Fuera; sus casos de Swift tampoco se pasan.
Por qué: son del lote de estadísticas de grupo. Alternativa descartada: portar el cálculo sin pantalla que lo use.
