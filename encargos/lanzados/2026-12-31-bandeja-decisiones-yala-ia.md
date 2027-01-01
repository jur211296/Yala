# Guardar «Sugerido por Yala IA» junto con el pendiente de la Bandeja
---
card: YAL-937
escrito: 2026-12-30
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/Models/InboxDraft.swift, Yala/App/Logic/AvisoBancoIA/AvisoBancoSugeridos.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/DeltaEmitter.swift, capability_manifest.json, qa/cloud/bandeja_2_4_sugerido_ia.sql, qa/cloud/bandeja_2_4_sugerido_ia_rollback.sql, supabase-staging.ddl, webapp/src/worker/lecturas/bandeja.ts, YalaTests/AvisoBancoIA/AvisoBancoIALogicaTests.swift, webapp/test/paridad3-bandeja/worker.test.ts, Web/src/components/PrivacyPage.astro, Yala/Services/CloudSync/AccountLinkReemit.swift
---

## Contexto

Primera de dos piezas encadenadas. La segunda, `bandeja-conecta-tu-ia`, cambia la tarjeta «Conecta tu IA» y los textos restantes.

La sesión «Bandeja: varios a la vez, deshacer, aprendizaje, avisos y textos en la web» (YAL-877, PR https://github.com/jur211296/Yala/pull/1816, integrado en 2.4) cerró antes de que Jürgen contestara sus preguntas. El 30-dic-2026 a las 17:59 (hora de Lima; decisión 01MB4JVXKW2456CNGHPTRVVF4M) Jürgen aprobó que la app suba la marca «Sugerido por Yala IA» junto con el pendiente y que la web la muestre. No se vuelve a preguntar.

## Qué se pide

Al arrancar, revisa si algo ya está hecho en tu base y no lo repitas.

1. **Marca junto con el pendiente.**
   - Hoy `Yala/App/Logic/AvisoBancoIA/AvisoBancoSugeridos.swift` sube solo las últimas 50 marcas en una preferencia sincronizada aparte, `bandejaSugeridosIA`, y `webapp/src/worker/lecturas/bandeja.ts` lee esa preferencia.
   - Guarda la marca en el propio pendiente (`Yala/Models/InboxDraft.swift`, tabla `inbox_drafts`): qué cuenta y qué subcategoría propuso la IA. La app la sincroniza con el pendiente y la web la lee de ahí, en la fila y en el detalle. Si la persona cambia lo propuesto, la marca desaparece, como ahora.
   - Jürgen pide que un encargo de Yala toque como máximo unos 15 archivos. Para mantener este alcance, centraliza el guardado: puedes agregar en `Yala/Models/InboxDraft.swift` la copia de la marca local al pendiente, de modo que los tres servicios que hoy llaman a `AvisoBancoSugeridos.apuntar` (`ApplePayIASugerencia.swift`, `BandejaIAServicio.swift` y `BankEmailDraftService.swift`) no necesiten cambios. Si prefieres ajustarlos, compensa dejando otros archivos sin tocar y mantén el total en unos 15.
2. **SQL y manifiesto.**
   - Escribe una migración nueva, idempotente y con su reversa: `qa/cloud/bandeja_2_4_sugerido_ia.sql` y `qa/cloud/bandeja_2_4_sugerido_ia_rollback.sql`. Sigue el precedente de `qa/cloud/g40_01_inbox_draft_chosen_group.sql`. Da a la web solo el permiso de lectura necesario para esta marca; no amplíes lo que recibe el conector de IA ni ninguna otra IA.
   - Agrega la columna a `capability_manifest.json` con la siguiente versión libre. Comprueba `origin/2.4` y los PR abiertos; otras sesiones, como las de devoluciones, también agregan campos. Si después del rebase la versión choca, usa la siguiente libre. El gateway deriva del manifiesto; ajústalo solo si es indispensable.
3. **Compatibilidad.** La app y la web deben seguir funcionando antes de que se aplique el SQL y con versiones anteriores de la app. Conserva la lectura de la preferencia anterior como respaldo, y sube con su pendiente las marcas anteriores que todavía existan en el teléfono. Los otros iPhone de la misma persona deben seguir viendo la marca. Si hace falta ajustar los esquemas de CloudKit, sigue el procedimiento del repo y anota en el PR lo que deba hacerse a mano.
4. **Despliegue.** En la sección «Despliegue» del PR y en el cierre, deja anotado para Dan el SQL (primero staging, después producción) y el gateway (el orden es SQL, gateway, app y web). Dan lo aplica después del merge.
5. **Privacidad.** Este cambio modifica cómo se guarda un dato en la nube. Revisa la política de privacidad (`Web/src/components/PrivacyPage.astro` y sus textos en `Web/src/i18n/translations.ts`). Si no cubre la nueva marca, actualízala en todos sus idiomas y anótalo en el PR; si ya la cubre, explica en el PR por qué basta. Indica también si la IA recibe algún dato distinto.

## Qué NO hay que tocar

- No subir los avisos a la nube ni mandar datos nuevos a una IA. No cambiar la tarjeta «Conecta tu IA» ni los textos, que son de la segunda pieza. No desplegar ni aplicar SQL en ningún entorno.
- Los cambios de devoluciones de otras sesiones, los datos reales de usuarios y `marketing/`.

## Cómo se sabe que está bien

- Un pendiente sugerido por Yala IA en el iPhone muestra «Sugerido por Yala IA» en la fila y el detalle de la web, sin el límite de los últimos 50, y la marca desaparece si la persona cambia lo propuesto. Sin la migración, la app y la web siguen funcionando. Se revisó la política de privacidad y las pruebas pasan.
- Pruebas: un pendiente nuevo con sugerencia de la IA viaja con su marca del iPhone a la nube y a la web; con más de 50 pendientes, el más antiguo conserva su marca; sin la migración, la app y la web siguen funcionando y muestran las marcas anteriores; el conector de IA no recibe permisos nuevos.
- La migración y su reversa se prueban en un Postgres local.
- `npm run typecheck` y las pruebas de `webapp/`, las pruebas del gateway si es necesario, y las pruebas de la app, en verde. `/verify` y `/gate`.
- El PR lleva `Part of YAL-937` e indica el nombre del campo para la segunda pieza.

## Rama

Arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch` y un solo rebase sobre `origin/2.4`; después, compila y prueba una vez.

## Reglas de trabajo y entrega

- Antes de diseñar, usa Mobbin como referencia de diseño y mira ~/Claude/referencias-ui/README.md; usa lo que aplique como inspiración. En el PR cita las referencias usadas; no copies marcas ni pantallas. Todo texto nuevo va en español neutro latinoamericano y se traduce a los idiomas de Yala.
- Puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA conectado por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, revisa xcrun simctl list devices booted. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador, sin reintentar en bucle.
- Pruebas de interfaz: durante el trabajo corre solo las que toca el cambio; la suite completa, una sola vez al final. Dos timeouts significan prueba inestable: anótalo y sigue. Tope de 30 minutos antes de dejar un checkpoint o preguntar, según el modo. Ninguna espera de más de 3 minutos sin escribir avance. No compiles iOS en paralelo con otra sesión de la misma máquina si la carga pasa los núcleos.
- Pipeline de Yala: 1) limpiar simuladores muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados; 2) compilar con xcodebuild -jobs 2 sin simulador encendido; 3) encender 1 simulador; 4) pruebas; 5) apagar y limpiar ese simulador. No solapes compilación, simulador y pruebas de interfaz.
- Al cerrar, apaga los simuladores que usaste y borra sus datos, sin tocar los de otra sesión viva. Borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. Si un borrado falla, dilo en el cierre.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Un solo PR a 2.4, en auto-merge. Commits y PR sin firma de IA: nada de Co-Authored-By ni de «Generated with». Si queda algo que realmente bloquee el encargo o el cierre, márcalo en «Necesita de ti» con el prefijo BLOQUEANTE:.
- No esperes el CI ni el merge de otros PR. Con el trabajo completo, deja el PR en auto-merge y cierra con /cerrar-total.

## Paso 0

Resuelto el 2026-12-31 por la sesión, sin preguntas vitales abiertas.

1. **Dónde vive la marca.** Un solo campo de texto opcional en el pendiente: `InboxDraft.aiSuggestionRaw` en la app, `ai_suggestion_raw` en la nube, `CD_aiSuggestionRaw` en iCloud. Formato «cuenta:subcategoría»; un lado vacío significa que la IA no lo propuso. Es el formato de la preferencia de hoy sin el instante. **Este es el nombre que usa la segunda pieza.**
2. **Versión del manifiesto: 21.** La 20 es de devoluciones (servidor en 2.4, app en el PR #1846). Declarar la 21 obliga a entender la 20, así que la rama se apoya en la de #1846.
3. **Quién la escribe.** `AvisoBancoSugeridos.apuntar` sigue apuntando en el teléfono y en la preferencia, y al terminar copia la marca al pendiente. Los tres servicios no cambian. Al arrancar, la misma copia recorre los pendientes que tengan una marca anterior y el campo vacío.
4. **Cuándo se copia.** Solo a pendientes, solo si el campo está vacío y solo si lo propuesto sigue puesto. Excepción: si la IA hace una segunda propuesta para el mismo pendiente, vale la última, como en el teléfono. No toca `updatedAt`.
5. **Cuándo deja de verse.** Como hoy: se compara lo propuesto con lo que tiene el pendiente. El campo no se borra.
6. **Quién la lee.** La app lee el campo y, si está vacío, la marca de antes. La web hace lo mismo con la columna y la preferencia. Sin la migración, la lectura de la columna falla sola y queda la preferencia.
7. **Permisos.** `grant select (ai_suggestion_raw)` solo a `yala_web`. El conector de IA (`yala_mcp_reader`) no la recibe; el SQL lo comprueba y aborta si la recibiera.
8. **Versiones anteriores.** La preferencia se sigue escribiendo: un iPhone sin actualizar y una web sin desplegar siguen viendo las últimas 50.
9. **iCloud.** Campo nuevo en los esquemas de desarrollo del repo. El de producción lo despliega Dan antes de TestFlight; la prueba de paridad lo deja anotado como pendiente.
10. **Fuera del `toca`, decidido sin preguntar** (lo exige el precedente de `chosen_group_id` y nadie más los toca): `CloudSyncEngine.swift` (apuntar la columna suprimida), `InboxDraftRowView.swift` (leer el campo), `AppBootstrapper.swift` (la copia de las marcas anteriores), `PersonalExportPendingCounter.swift` (que esa copia no cuente como cambio de la persona), los esquemas de iCloud y las pruebas de paridad de app y gateway.
