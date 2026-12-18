Yala
# Yala web: registrar gastos, ingresos y transferencias directo en la nube, y editar o borrar en Registros (2/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/worker/escrituraPersonal.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/apuntar/apuntar.css, webapp/src/client/app/Registros.tsx, webapp/src/client/app/FilaRegistro.tsx, webapp/src/client/app/registro.ts, webapp/src/client/i18n/areas/apuntar.ts, webapp/src/client/i18n/areas/registros-detalle.ts, webapp/test/escritura-personal/movimientos.test.ts, tickets/backlog/2026-12-17-web-app-escritura-directa-2-movimientos.md, tickets/done/2026-12-17-web-app-escritura-directa-2-movimientos.md
depende: Yala/web-app-escritura-directa-1-base-sql-y-worker
cierre: cierra-sola
esfuerzo: high
card: YAL-574
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 2 de 9 de la escritura directa en Yala web (autorizada por Jürgen en `t2456u` y `t2457u`). Card YAL-574 (https://linear.app/yala-pe/issue/YAL-574). Depende de la parte 1 (`web-app-escritura-directa-1-base-sql-y-worker`). Unas 2 h.

## Contexto
- Hasta ahora, «Apuntar» en la web enviaba un borrador a la cola `mail_drafts` del gateway esperando a que el iPhone lo recogiera y aprobara en la Bandeja.
- Con la parte 1 ya existen `web_upsert_tx_item`, `web_delete_tx_item`, `web_create_transfer` y el cliente `escrituraPersonal.ts`.
- En esta parte 2 conectamos «Apuntar» y «Registros» para crear gastos, ingresos y transferencias directo en `tx_items` en Supabase y editar/borrar movimientos existentes desde la web.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/rutasEscritura.ts`, `escrituraPersonal.ts`):**
   - `POST /api/movimientos/crear`: valida monto, tipo (`expense` | `income` | `transfer`), cuenta origen (y cuenta destino si es transferencia), moneda, fecha, subcategoría, etiquetas, nota; calcula el grupo de coherencia `money` (`amount`, `amount_in_preferred_currency`, `exchange_rate`, `preferred_currency_code`, `is_exchange_rate_provisional`) usando los tipos de cambio ya disponibles en el Worker / `shared-core/`; invoca `web_upsert_tx_item` o `web_create_transfer`.
   - `POST /api/movimientos/editar`: actualiza un `tx_item` existente respetando el grupo `money` cuando cambia el monto o la moneda.
   - `POST /api/movimientos/borrar`: ejecuta soft-delete tombstone vía `web_delete_tx_item` para que el iPhone lo elimine al sincronizar.
2. **Cliente API (`webapp/src/client/app/api.ts`):**
   - Métodos `crearMovimiento`, `editarMovimiento`, `borrarMovimiento`, con manejo limpio de 409 (cuenta congelada/en modo iCloud).
3. **UI `Apuntar.tsx` y `Registros.tsx` / `FilaRegistro.tsx`:**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX antes de diseñar el selector de gasto/ingreso/transferencia y la hoja de edición/borrado.
   - Reemplaza el guardado en borrador de `Apuntar.tsx` por creación directa en la nube (gasto, ingreso y transferencia entre cuentas), actualizando de inmediato saldos y listas sin decir «espera a abrir tu iPhone».
   - Permite abrir cualquier movimiento en `Registros.tsx` / `FilaRegistro.tsx` para editarlo o borrarlo (con confirmación explícita antes de borrar) y refrescar la vista limpiamente.
   - Actualiza textos en `i18n/areas/apuntar.ts` y `i18n/areas/registros-detalle.ts`.
4. **Pruebas (`webapp/test/escritura-personal/movimientos.test.ts`):**
   - Creación de gasto, ingreso y transferencia (validando par atómico y grupo `money`), edición, borrado tombstone y manejo de 409.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Apuntar crea directo en la nube sin pasar por `mail_drafts`; Registros edita y borra con confirmación y refresca la lista.

## Qué NO hay que tocar
- `webapp/supabase/` (salvo si detectas un bug bloqueante real; si pasa, repórtalo en el cierre), `gateway/`, `shared-core/`, `Yala/`, `YalaTests/`, `qa/`.
- Nada de deploy ni SQL contra Supabase/Cloudflare.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-574`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Tamaño?** → Cabe en una pieza: 13 ficheros de `toca:` más uno nuevo y dos líneas en `Shell.tsx`.
Por qué: rutas, cliente, UI y pruebas de un mismo flujo; partirlo dejaría una UI sin servidor. Alternativa descartada: separar la UI de Registros, que no se puede probar sin las rutas.

**D2 · ¿Dónde viven los manejadores?** → Fichero nuevo `webapp/src/worker/escrituraMovimientos.ts` y una línea por ruta en `RUTAS_DE_ESCRITURA`.
Por qué: es lo que pide la cabecera de `rutasEscritura.ts` («escribe el manejador en su fichero»); un fichero nuevo no choca con nadie. Alternativa descartada: meterlo en `escrituraPersonal.ts`, que es la base común de las partes 3 a 9.

**D3 · ¿Signo y forma del cuerpo?** → La página manda el importe positivo y `tipo` en español (acepta también `expense|income|transfer`); el Worker pone el signo como la app (gasto negativo, ingreso positivo).
Por qué: el signo es regla de datos, no de interfaz. Alternativa descartada: que la página mande el signo.

**D4 · ¿Grupo `money`?** → Divisa principal = la de tus preferencias (o la más común de las cuentas); tasa del día UTC de la fecha con `convertOn`; `exchange_rate = |en tu divisa / importe|`; provisional si la calidad no es `exact`.
Por qué: es la fórmula de `NewTransactionViewModel` medida en Swift. Alternativa descartada: dejar la conversión al iPhone, que deja el registro sin cifra en Panel y Estadísticas hasta que se abra.

**D5 · ¿Hora del registro?** → Hoy: la hora de ahora. Otro día: mediodía de tu zona. `local_day` = el día elegido.
Por qué: mediodía no cae en el borde de ningún día por cambio de hora. Alternativa descartada: medianoche, la trampa de `DateInterval` del CLAUDE.md.

**D6 · ¿Subcategoría de transferencia?** → Se busca la que ya existe por nombre (`transferNames` y `seededTransferNames` de la app) entre las de sistema o sembradas; la de sistema primero; la de gasto para la salida y la de ingreso para la entrada. Si no hay, va sin subcategoría: la web no la crea.
Por qué: la nube no guarda el papel de sistema; crearla desde la web duplicaría la del iPhone. Alternativa descartada: crearla, que también pide `web_upsert_subcategory` y es de la parte de categorías.

**D7 · ¿Divisas distintas en una transferencia?** → La salida va en la divisa de la cuenta de origen; lo que llega, en la de destino: lo escribe la persona (campo «Llegan» solo si las divisas difieren) o, si lo deja vacío, se convierte con la tasa del día.
Por qué: así lo hace `TransferPairFactory`. Alternativa descartada: forzar la conversión, que no deja apuntar lo que de verdad cobró el banco.

**D8 · ¿Nota por defecto de una transferencia?** → La página manda «Transferencia a X» / «Transferencia de X» en su idioma (`nota_salida`, `nota_entrada`); si la persona escribe una nota, va en las dos patas.
Por qué: el Worker no sabe el idioma de la página. Alternativa descartada: dejarla vacía, que en el iPhone enseña una fila sin texto.

**D9 · ¿Qué se edita de una transferencia?** → Solo la nota (de esa pata) y la fecha (de las dos). Importe y cuentas: borrar y volver a crear; la hoja lo dice.
Por qué: la base rechaza tocar importe, cuenta o divisa de una pata. Alternativa descartada: borrar y recrear por detrás al editar, que cambia los ids y rompe enlaces.

**D10 · ¿Gastos de grupo y ajustes de saldo?** → Gastos de grupo: ni editar ni borrar (se hace desde el grupo, como en la app). Ajustes de saldo: borrar sí, editar no.
Por qué: la base protege los de grupo; editar un ajuste cambia el saldo de una forma que la app solo permite desde la cuenta. Alternativa descartada: dejar editar ajustes.

**D11 · ¿Etiquetas?** → El Worker las acepta y valida (`etiquetas`: lista de ids); la hoja no las ofrece todavía y al editar no se tocan.
Por qué: la hoja actual no tiene etiquetas y añadirlas es diseño nuevo. Alternativa descartada: añadir el selector ahora.

**D12 · ¿Borradores de la web que ya existen?** → «Editar borrador» de la Bandeja sigue igual (`/api/borradores/editar`). Lo nuevo crea directo; nada nuevo va a `mail_drafts`.
Por qué: puede quedar alguno pendiente en la cola y hay que poder corregirlo. Alternativa descartada: quitar esa ruta, que dejaría huérfanos los pendientes.

**D13 · ¿Refrescar saldos y listas tras guardar?** → Dos líneas en `Shell.tsx` (fuera de `toca:`): el aviso «Guardado» y subir `refresco`, que ya recarga Panel, Cuentas y Registros.
Por qué: Apuntar vive en el Shell y no tiene otra forma de avisar. `turno_merge.py ver`: nadie más toca `Shell.tsx`. Alternativa descartada: un evento global del navegador, más código para lo mismo.

**D14 · ¿Confirmación de borrado?** → En la propia hoja del detalle, en dos pasos («Borrar» → «¿Eliminar «X»?» con Cancelar / Eliminar); en transferencias añade «También se borra su otra mitad, en la otra cuenta.» (textos de la app).
Por qué: `confirm()` del navegador bloquea la página y no sigue el diseño. Alternativa descartada: un modal aparte.

**D15 · ¿Referencia de diseño?** → Mobbin no tiene sesión en Chrome; la referencia es la propia app iPhone (Nuevo registro con tres tipos y la ficha del registro), con los componentes `Hoja` y los estilos de la web.
Por qué: la regla de casa dice seguir con otra referencia si no hay sesión, y la app es el sistema de diseño que manda.
