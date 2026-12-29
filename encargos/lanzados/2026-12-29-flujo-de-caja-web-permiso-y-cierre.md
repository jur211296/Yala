Yala
# Terminar Flujo de caja en Yala web: permiso de lectura, privacidad y merge
---
card: YAL-812
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
toca: webapp/supabase/web8_04_flujo_lectura.sql, webapp/supabase/web8_04_rollback.sql, webapp/src/client/app/FlujoDeCaja.tsx, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/flujo.css, webapp/src/client/app/navegacion.ts, webapp/src/client/i18n/areas/flujo.ts, webapp/src/worker/lecturas/flujo.ts, webapp/src/worker/lecturas/flujoCalculo.ts, webapp/src/worker/rutas.ts, webapp/test/flujo.test.ts, YalaTests/MCP/WebFlujoParityGoldenTests.swift, mcp/test/golden/flujo-parity.json, Web/src/components/PrivacyPage.astro, tickets/blocked/2026-12-28-web-rediseno-12-reportes-flujo-de-caja.md, tickets/done/2026-12-28-web-rediseno-12-reportes-flujo-de-caja.md
---

## Contexto

Escrito el 2026-12-29. Es la continuación de la pieza 12 de 14 del rediseño de app.yala-app.pe. El PR en borrador https://github.com/jur211296/Yala/pull/1764 (rama `encargo/2026-12-28-web-rediseno-12-reportes-flujo-de-caja`) ya trae la pestaña «Flujo de caja» de Reportes, de solo consulta, pero no se mergeó porque el rol de solo lectura `yala_mcp_reader` no puede leer `cashflow_plans`, `cashflow_lines` ni `cashflow_overrides`.

**Decisión de Jürgen (29-dic, 07:14, en la card): «Web y la IA», la opción A.** Yala web y el conector de IA pueden leer el plan de flujo de caja de cada persona: solo sus propias filas y sin escritura. El 29-dic a las 08:23 dio el GO para esta continuación. En la misma nota hay dos cosas para tener en cuenta:
- La política de privacidad no menciona el plan de flujo de caja entre lo que puede leer la IA. Hay que actualizarla.
- Los préstamos con personas no suben a la nube, así que quien tenga uno abierto verá en la web un cierre distinto al del iPhone.

## Qué se pide

1. Trabaja en la rama `encargo/2026-12-28-web-rediseno-12-reportes-flujo-de-caja` (el borrador ya abierto) y súmale tus commits; ese mismo borrador es tu entrega.
2. **SQL sin aplicar**, con el molde de `webapp/supabase/web4_01_metas_lectura.sql`:
   - `webapp/supabase/web8_04_flujo_lectura.sql`: el núcleo que está en el cuerpo del PR (`grant select` y una política `mcp_reader_select_own` con `(select auth.uid()) = user_id` en las tres tablas), con comprobaciones previas y posteriores.
   - `web8_04_rollback.sql`: la marcha atrás.
   - Verifica por solo lectura contra el catálogo de staging (conector de Supabase o los scripts del repo), sin aplicar nada, que las columnas y los nombres de las políticas no choquen. **No apliques el SQL en ningún entorno**: lo aplica Dan.
3. **Sin permiso, sin error.** Si la lectura falla por permiso (por ejemplo, antes de que Dan aplique el SQL), la pestaña muestra «Aquí todavía no puedes ver tu flujo de caja» en vez de un error. Agrega una prueba para ese caso.
4. **Préstamos.** Si hay préstamos con personas que no están en la nube, agrega una línea discreta que avise que el cierre puede diferir del iPhone. Si la web no puede saber si hay préstamos, deja el aviso fijo en la ayuda de la pestaña. Decide tú cuál y anótalo en «Decidido sin consultar».
5. **Privacidad.** Actualiza `Web/src/components/PrivacyPage.astro`, y las traducciones donde vivan sus textos, para agregar el plan de flujo de caja (plan, líneas y ajustes) entre lo que pueden leer la web y el conector de IA, solo de la propia persona y sin escribir. Si los textos están en otro archivo, puedes ampliar el `toca:` a ese archivo. Pon el texto exacto en español en el cierre para que Jürgen lo vea.
6. **Entrega.**
   - Quita el aviso de «No mergear» del cuerpo del PR y sácalo de borrador; puede ir con auto-merge. La web se despliega recién con la salida de la 2.4, así que mergear es seguro.
   - En «Despliegue», el PR dice que Dan aplica `web8_04_flujo_lectura.sql` en staging y en producción, y que después se prueba la pestaña con una cuenta de staging.
   - Mueve la nota de `tickets/blocked/` a `tickets/done/`.
   - Commits y PR sin firma de IA (el hook la rechaza).
   - Termina con `/cerrar-total` (cierre autónomo).

## Qué NO hay que tocar

- No apliques SQL ni cambies permisos en staging ni en producción.
- No des escritura.
- No toques otras tablas ni el resto del rediseño.
- No despliegues nada.

## Cómo se sabe que está bien

- El SQL y su marcha atrás están en el repo, verificados contra el catálogo de staging y sin aplicar.
- La pestaña funciona con el permiso y muestra el aviso amable sin él.
- La política de privacidad menciona el plan de flujo de caja.
- Las pruebas de `webapp/` y la prueba golden de paridad están en verde.
- El PR #1764 está listo para mergear, con la nota en `tickets/done/`.


## Paso 0 — decisiones

> Resueltas en semi, sin preguntar: ninguna es vital. Se discuten en el PR.

**D1 · ¿Aviso de préstamos según la persona o fijo?** → Fijo: una línea al pie de la pestaña, cuando hay saldo de cierre.
Por qué: la app guarda la marca «es un préstamo» solo en el teléfono, así que la web no puede saber si hay alguno. La pestaña no tiene ayuda donde ponerlo. Alternativa descartada: crear una ayuda nueva solo para esto.

**D2 · ¿Dónde va la web en la política?** → En el punto «Yala en el navegador» de la sección 4, que ya existía; el conector, en «Qué puede leer» de la sección 8.
Por qué: cada lector busca ahí. Alternativa descartada: una sección nueva. Los textos viven en `Web/src/i18n/translations.ts` (11 idiomas), no en `PrivacyPage.astro`: se amplía el `toca:` a ese archivo.

**D3 · ¿La página de permiso del conector (`mcp/src/pages.ts`) también lo dice?** → No se toca.
Por qué: el conector no tiene hoy ninguna herramienta que lea el plan, y el archivo está fuera del encargo. Queda escrito en `docs/DECISIONS.md` para quien añada esa herramienta.

**D4 · ¿Cómo se prueba el SQL sin aplicarlo?** → Catálogo de staging y producción en solo lectura, y una corrida completa en un Postgres local desechable.
Por qué: aplicarlo con `rollback` en staging también es tocar staging. Alternativa descartada: esa.

**D5 · Decisión pendiente del chat (Live Activities apagadas)** → Se registra en `docs/DECISIONS.md`; no se construye aquí.
Por qué: ya tiene su card, YAL-819.
