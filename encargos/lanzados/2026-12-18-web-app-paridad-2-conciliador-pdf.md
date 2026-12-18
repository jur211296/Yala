Yala
# Yala web paridad: conciliador de estados de cuenta PDF para cuentas bancarias y tarjetas de crédito (2/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/worker/conciliador.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Conciliador.tsx, webapp/src/client/app/conciliador.css, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/navegacion.ts, webapp/src/client/app/pantallas.ts, webapp/src/client/i18n/areas/conciliador.ts, webapp/test/paridad/conciliador.test.ts, tickets/backlog/2026-12-17-web-app-paridad-2-conciliador-pdf.md, tickets/done/2026-12-17-web-app-paridad-2-conciliador-pdf.md
depende: Yala/web-app-paridad-1-importar-csv-excel
cierre: cierra-sola
esfuerzo: high
card: YAL-583
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 2 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-583 (https://linear.app/yala-pe/issue/YAL-583). Depende de `Yala/web-app-paridad-1-importar-csv-excel`. Unas 2 h.

## Contexto
- En iOS existe el Conciliador de estados de cuenta PDF (y las decisiones de Jürgen `t2454u` / `t2454s13480` para tarjetas de crédito: **doble moneda en un solo PDF** —p. ej. PEN + USD en la misma subida— y **detección de cuotas ya registradas** para no duplicar compras en cuotas existentes).
- Lee la lógica vigente del conciliador en `Yala/` (solo lectura) para alinear criterios de emparejamiento, doble moneda y detección de cuotas.

## Qué se pide
1. **Motor de conciliación (`webapp/src/worker/conciliador.ts`, `rutasEscritura.ts`):**
   - `POST /api/conciliador/analizar`: recibe los movimientos extraídos del PDF (o texto/páginas parseadas en cliente con validación estricta de tamaño) y la cuenta seleccionada (bancaria o tarjeta de crédito); soporta 1 o 2 monedas en el mismo estado de cuenta (enlazando la cuenta hermana de la otra moneda si aplica), compara contra `tx_items` existentes en Supabase y detecta cuotas ya registradas.
   - `POST /api/conciliador/aplicar`: crea los movimientos faltantes y concilia/marca los emparejados directo en Supabase vía `web_upsert_tx_item`.
2. **UI (`Conciliador.tsx`, `conciliador.css`, `CuentaDetalle.tsx`, `api.ts`, `navegacion.ts`, `pantallas.ts`, `i18n/areas/conciliador.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para revisión de estados de cuenta, emparejamiento visual (coincidencias / faltantes / cuotas ya registradas) y doble moneda.
   - Acceso directo desde `CuentaDetalle.tsx` (tanto en cuentas bancarias como en tarjetas de crédito).
3. **Pruebas (`webapp/test/paridad/conciliador.test.ts`):**
   - Conciliación bancaria, tarjeta de crédito en doble moneda en una sola subida, detección de cuotas ya registradas (sin duplicar) y creación directa de faltantes.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Subir un PDF bancario o de tarjeta (incluyendo doble moneda y cuotas) permite revisar diferencias y conciliar directo en Supabase.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `webapp/supabase/`, `Yala/`, `YalaTests/`, `qa/`.
- Sin llamadas reales a APIs pagas ni despliegues.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-583`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Dónde corre la comparación.** Las rutas de escritura no aceptan cuerpos de más de 4 KB (`MAX_JSON_BYTES` de `app.ts`, fuera del `toca`) y un estado de cuenta trae decenas o cientos de filas. ⇒ El PDF y sus filas NO viajan (como en Importar): `POST /api/conciliador/analizar` recibe `{cuenta, periodo?}` y devuelve el período (ciclo o mes), los 13 elegibles, la fecha de pago del ciclo y, por cada línea de la cuenta (principal + línea en otra divisa), sus registros del período, el saldo inicial y las compras en cuotas de antes. La comparación la hace el motor puro (`client/app/conciliadorMotor.ts`, port 1:1 de `ConciliadorMotor` + `ConciliadorTarjeta`), que usan la página y el Worker. Contradice la letra del encargo («recibe los movimientos extraídos»): gana el límite medido.
2. **Cómo se lee el PDF.** iOS lo lee con IA (gateway, pagado); el encargo prohíbe gasto y tocar `gateway/`. ⇒ Lectura local en el navegador, sin dependencias (`client/app/estadoDeCuentaPdf.ts`): texto de las páginas (FlateDecode con `DecompressionStream`, ToUnicode, anchos) y un lector de filas determinista (fecha, descripción, monto, columnas cargo/abono/saldo y S/ / US$ por posición, signo de tarjeta). PDF cifrado o escaneado ⇒ aviso y la vía «Pegar el texto», que usa el mismo lector. Fichero nuevo fuera del `toca`: no choca con nadie.
3. **Qué guarda «aplicar».** `POST /api/conciliador/aplicar` en lotes bajo 4 KB: crea los faltantes marcados (reutiliza la validación y el empaquetado de `importar.ts`: `web_upsert_tx_item` + grupo `money`, ids desde la página, idempotente) y cambia el monto de los «monto distinto» que la persona acepta («Usar el del banco»). No hay campo de «conciliado» en `tx_items`: emparejar no escribe nada (igual que iOS).
4. **Fuera de esta parte (iOS sí lo hace):** mandar a la Bandeja, mover «solo en Yala» a otra cuenta, aprender el alias del comercio y el ajuste de saldo final. Los faltantes entran sin categoría (la web no sugiere categoría sin IA), con el nombre del banco como nota.
5. **Pro.** En iOS es Pro con una gratis porque la lectura cuesta IA. En la web la lectura es local y gratis ⇒ sin candado. Queda como decisión de producto para Jürgen (no bloqueante).
6. **Mobbin:** sin sesión iniciada en Chrome ⇒ referencia = el propio conciliador de iOS (maquetas A1 elegidas por Jürgen) y la hoja de Importar de la web.
7. **Acceso:** fila «¿No cuadra con tu banco?» en el detalle de toda cuenta no archivada (bancaria o tarjeta). Una cuenta de sistema (Grupos) la rechaza el Worker con 403.
