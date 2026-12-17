Yala
# Yala web: la Bandeja con su moneda, cerrar una hoja no te saca de donde estás y el permiso de web5_01 (pulido 2 de la auditoría)
---
toca: webapp/supabase/web5_01_bandeja_columnas.sql, webapp/supabase/web5_01_rollback.sql, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/worker/lecturas/bandeja.ts, webapp/test/navegacion.test.ts, webapp/test/bandeja.test.ts, webapp/src/client/i18n/areas/bandeja.ts, tickets/backlog/2026-12-17-web-app-pulido-bandeja-y-cierres.md, tickets/done/2026-12-17-web-app-pulido-bandeja-y-cierres.md
cierre: cierra-sola
esfuerzo: high
card: YAL-559
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 12:30 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó este lote el 17-dic a las 12:20 Lima, en el chat de Frank (decisión t2447s13433), tras la auditoría exhaustiva de la web (`docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md`, PR #1552, card YAL-555). Es el lote de pulido 2 de 8, **frena producción** y **trae el arreglo del permiso de `web5_01`**. card YAL-559, https://linear.app/yala-pe/issue/YAL-559. Unas 2 h. Es independiente del lote de pulido 1 (`web-app-pulido-cifras-y-pestanas`): sus `toca:` no se cruzan.

## Contexto
- `webapp/supabase/web5_01_bandeja_columnas.sql` (lote 14, Bandeja) crea la función `yala_web_fuentes_unidas(text)` y le quita el `EXECUTE` a `public`, `anon` y `authenticated` (`web5_01_bandeja_columnas.sql:99`), pero nunca se lo da a `yala_mcp_reader`, el rol de la web. Como la vista `inbox_draft_joins` llama a esa función, «Unido con…» no saldría nunca en la Bandeja aunque se aplique el SQL. Dan **todavía no ha aplicado `web5_01`** en ningún entorno y no debe hacerlo hasta que este lote entre.
- Si cierras la hoja mientras exporta, la web te lleva al Panel (`Registros.tsx:396`); el mismo patrón está en Nuevo registro y en Grupos. En la Bandeja, los importes pueden salir sin moneda y Atrás la cierra entera.
- Yala web vive en `webapp/`; lee `webapp/README.md` y el informe de la auditoría. La app de iOS en origin/2.4 es la referencia, solo para LEER.

## Qué se pide
1. **`web5_01_bandeja_columnas.sql`:** da `EXECUTE` de `public.yala_web_fuentes_unidas(text)` a `yala_mcp_reader` y compruébalo en el bloque final con `has_function_privilege` (que el SQL aborte con `raise exception` si el rol no puede ejecutarla, y que `anon` y `authenticated` sigan sin poder). Sigue idempotente y aditivo. **`web5_01_rollback.sql` revierte también ese permiso**, igual de idempotente. **Esto va primero**, antes de que Dan lo aplique. No lo apliques tú.
2. **Cierres tardíos:** un cierre que llega tarde (exportar, enviar, gasto, pago) solo cierra su propia hoja; si ya no está, no toca el historial. Aplícalo en Registros, Nuevo registro y Grupos (`navegacion.ts`, `Registros.tsx`, `Shell.tsx`, `Grupos.tsx`, `Personas.tsx`).
3. **Bandeja, moneda:** moneda, cuenta e ícono desde `account_ref` y `subcategory_ref` cuando faltan los guardados, como `InboxDraft.swift` (`lecturas/bandeja.ts`, `Bandeja.tsx`).
4. **Bandeja, Atrás:** el detalle de un pendiente entra en el historial: Atrás y Esc vuelven a la lista. Sin fecha, no se enseña la de llegada como «Fecha» (`BandejaDetalle.tsx`).

## Cómo se sabe que está bien
- El SQL falla al aplicarse si el rol no puede ejecutar la función (pruébalo leyendo el SQL con una prueba de texto en `webapp/test/bandeja.test.ts`; no hay Postgres que aplicar), y su marcha atrás quita el permiso.
- Exportar, Esc antes de terminar y esperar: sigues en Registros.
- Un pendiente de Apple Pay en una cuenta en dólares sale con «$».
- Bandeja → un gasto → Atrás enseña la lista.
- Cada arreglo trae su prueba, que falla sin él. `npm run typecheck`, `npm test` y `npx vite build` en verde.

## Qué NO hay que tocar
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/`, `YalaUITests/`, `qa/`, `panel/`, `marketing/`: solo lectura. Nunca declares ni toques `Yala/`, `YalaTests/` ni `tickets/` enteros.
- De `webapp/supabase/` solo los dos archivos de `web5_01` del `toca:`. `web4_01` y los demás quedan como están.
- **No apliques ningún SQL** ni corras `ciclo_staging.py` ni nada contra Supabase (la Management API y su token quedan fuera). **Nada de despliegue ni de producción;** tampoco a staging: lo hace Dan.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.

## Pruebas y dispositivos
Sin simulador ni iPhone. Capturas de la web en local con el servidor de ejemplo.

## Entrega
- Al empezar, crea `tickets/backlog/2026-12-17-web-app-pulido-bandeja-y-cierres.md` (card YAL-559); al cerrar, muévelo a `tickets/done/` con su nota: qué se hizo, capturas y «Decidido sin consultar».
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después: cerrar Exportar a medias, un pendiente en dólares con «$» y Atrás en la Bandeja, más el diff del SQL explicado en una línea. El cierre lo enlaza.
- **Nota para Dan, en el cuerpo del PR y en el cierre:** este lote pide desplegar el Worker a staging y trae SQL: `web5_01_bandeja_columnas.sql` **corregido** (ya con el permiso a `yala_mcp_reader`), que Dan aplica en staging y luego en producción, con `web5_01_rollback.sql` como marcha atrás. Hasta que este PR entre, `web5_01` no se aplica.
- Cierra la card con `tablero cerrar YAL-559 …` (mira `tablero cerrar --help`). Si sale «ATASCADA ·», no muevas la card a mano: corre `tablero-desfase --reparar`.

## Reglas de la sesión (comunes a los lotes de pulido de Yala web)
- Base `origin/2.4`. Rama y PR en auto-merge. **Solo lectura:** ningún lote escribe en la sincronización ni añade operaciones de escritura.
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/` y `qa/` se leen y se importan; no se cambian. Un cálculo que falte se porta en `webapp/src/worker/lecturas/`.
- **Paridad con la app:** los casos salen de los tests de Swift citados, con los mismos números. Si una cifra no se puede igualar, se dice en el PR.
- Textos en los 16 idiomas, con el vocabulario de la app: busca la clave en `Yala/**/*.lproj` antes de inventar un texto. Sin dependencias nuevas.
- Cada pantalla tocada conserva vacío, carga y error con «Reintentar», y se mira en claro y oscuro a 390, 820 y 1280 px. Importes y textos buscados nunca van en la dirección ni en el título de la pestaña.
- Trae la prueba que falla sin el arreglo y pasa con él.
- Verifica en local con `npm run typecheck`, `npm test` y `npx vite build` en `webapp/`. El trabajo `webapp` del CI no es requisito para mergear.
- Capturas con el servidor de ejemplo de `docs/web-app/parecida-a-la-app/herramientas/`, copiado al scratchpad (fuera del `toca:`, no se commitea ahí). Sin simulador, sin iPhone y sin cuentas reales.
- Diseño: no inventes pantallas ni estilos nuevos. Si hace falta una referencia visual, usa **Mobbin** (conector mobbin) y deja lo que no esté decidido como propuesta en el artifact.
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. El despliegue del Worker y el SQL los hace Dan; tú dejas el cambio listo y la nota para él en el cuerpo del PR y en el cierre.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero (API de pago, créditos de uso) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice la card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en origin/2.4, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of YAL-559`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con /cerrar-total.
