Yala
# Pagos planificados: el logo elegido a mano del catálogo viaja a tus otros dispositivos en Modo Nube
---
card: tablero-el-logo-del-catalogo-elegido-a-mano-en-u-h04m
toca: Yala/Services/CloudSync/SyncCapability.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/AccountLinkReemit.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, YalaTests/LogoCatalogoNube/, YalaTests/CloudSync/AccountLineSyncTests.swift, capability_manifest.json, gateway/test/manifest.capability.test.ts, gateway/test/config.test.ts, qa/cloud/g41_01_scheduled_payment_brand_logo.sql, qa/cloud/g41_01_rollback.sql, qa/cloud/g41_01-remote.sh, qa/cloud/README.md, docs/RUNBOOK-staging-ddl.md, supabase-staging.ddl, qa/coverage/scheduled-payments.json, tickets/backlog/2026-12-06-logo-del-catalogo-en-modo-nube.md, tickets/done/2026-12-06-logo-del-catalogo-en-modo-nube.md
esfuerzo: high
cierre: cierra-sola
---

OK de Jürgen (6-dic, 17:59 Lima): «Sí, en cola una vez ese arreglo chico». La rama `2.4` ya no existe: base y PR van a `2.3.1`.

## Contexto
Hoy, si alguien elige a mano el logo de un comercio del catálogo para un pago planificado (por ejemplo el de un banco o una suscripción que Yala no reconoció por el nombre), ese logo no aparece en sus otros dispositivos cuando usa Modo Nube: el servidor no tiene dónde guardarlo. En iCloud sí viaja (`CD_brandLogoID` ya está en los esquemas `.ckdb`). Con la foto propia (`custom_logo_ref`, manifest v7) ya no hay problema: ese camino está resuelto.
- Hallazgo `h-1e55dbe85f` (bandeja de frank, 6-dic 17:56): «En el Modo Nube, el logo del catálogo elegido a mano (`brandLogoID`) no viaja: no tiene columna en el servidor. No se tocó.»
- Verificado el 6-dic sobre `origin/2.3.1` en `e23e25b445`: `ScheduledPayment.brandLogoID` existe en el modelo; ninguna columna `brand_logo_id` en `supabase-staging.ddl`, en `qa/cloud/` ni en `EntityEmissionMap`/`EntityApplyMap`; ningún PR ni card lo cubre. Vuelve a comprobarlo en tu primer paso por si cambió.
- Con una foto propia, la app deja `brandLogoID = "none"` para que una versión vieja enseñe el icono por defecto (`PagoLogoPropioAjuste`, `MerchantLogoPicker`). La opción «Sin logo» también es `"none"` y hoy tampoco viaja.
- Molde exacto a copiar: la columna más reciente del mismo tipo, `inbox_drafts.chosen_group_id` (manifest v13, migración `g40_01`: commit `708b59a92c`), y para un pago planificado `custom_logo_ref` (manifest v7, `g32_01`, commit `d321fa1049`). Léelos primero.

## Qué se pide
0. `git fetch`, worktree sobre `origin/2.3.1`. Confirma que sigue sin existir (grep de `brand_logo_id`, `brandLogoID` en `Yala/Services/CloudSync`, `qa/cloud`, `supabase-staging.ddl`, `capability_manifest.json`). Si ya existe, no hagas nada y ciérralo diciéndolo.
1. Ticket `tickets/backlog/2026-12-06-logo-del-catalogo-en-modo-nube.md` (pasa a done al cerrar).
2. Servidor, preparado y NO desplegado:
   - `qa/cloud/g41_01_scheduled_payment_brand_logo.sql`: `scheduled_payments.brand_logo_id text` NULLABLE, sin CHECK (mismo razonamiento que g32_01 y g40_01), idempotente, con la comprobación de grants y el orden de despliegue escritos arriba. Más `g41_01_rollback.sql` y `g41_01-remote.sh` (`state` y `apply`, como g40_01). Si `g41` ya está tomado, el siguiente libre.
   - `capability_manifest.json`: `manifest_version` 14 y la columna con `"since": 14` y `"safe": true`. Actualiza `gateway/test/manifest.capability.test.ts` y `gateway/test/config.test.ts` y corre los tests del gateway (`npm test` en `gateway/`).
   - `supabase-staging.ddl`, `qa/cloud/README.md` y una sección «PENDIENTE» en `docs/RUNBOOK-staging-ddl.md`, con el orden de despliegue: 1) migración en staging y luego producción, 2) Worker con `manifest_version: 14` en los dos gateways, 3) la app. Con comandos exactos, para que Dan los copie.
   - **No despliegues nada**: ni Supabase (ni staging ni producción), ni el Worker, ni CloudKit. Los despliegues los hace Dan.
3. App: `SyncCapability.brandLogoSince = 14`; emisión y aplicación de `brand_logo_id` solo desde la v14 (`EntityEmissionMap`, `EntityApplyMap`, `columnKeyPaths`); filtrado y apunte en `DeltaEmitter` y `CloudSyncEngine`; y reemisión de los pagos que ya tienen `brandLogoID` cuando el Worker pase a v14 (`AccountLinkReemit`), con el mismo molde de `chosen_group_id`. Una versión vieja del cliente no recibe, no escribe ni hashea la columna.
   - Reglas de convivencia: con foto propia el otro dispositivo sigue pintando la foto (la foto manda); `"none"` («Sin logo») también viaja; `nil` (automático) viaja como nulo y no pisa una elección más nueva del otro dispositivo (HLC por campo como el resto).
4. Tests en `YalaTests/LogoCatalogoNube/` (unitarios, sin interfaz): emisión y aplicación con y sin v14, reemisión de lo existente, convivencia con foto propia y con `"none"`, y que una versión vieja no emite la columna. Corre también `AccountLineSyncTests`, `PagoLogoPropioSyncTests`, `PersonalCloudKitSchemaParityTests` y los tests del gateway.
5. Actualiza `qa/coverage/scheduled-payments.json`. Si hace falta otro archivo fuera de `toca`, pide paso con `preguntar-bot`.
6. Entrega: artifact visual de Claude (no Markdown ni PDF), en lenguaje de usuario: qué pasaba, qué pasa ahora, y una tabla «Para Dan» con el orden y los comandos de despliegue.

## Qué NO hay que tocar
- Nada fuera de `toca`. Ni vistas ni textos (`Localizable.xcstrings`): no se pide cambio visible. Nada de la foto propia (`custom_logo_ref`) ni de CloudKit (los `.ckdb` ya tienen el campo).
- Nada de `Yala/App/Logic/FlujoMotorMes/`, `Yala/App/Logic/Calculators/` ni `YalaTests/FlujoMesQueNoCuadra/` (lote de Flujo de caja vivo en la Mini).
- Sin desplegar. Sin tocar los `.ckdb` sin commitear de ~/Yala.

## Cómo se sabe que está bien
- Los tests nuevos y los de sincronización y gateway, en verde. Ninguna prueba existente cambia de significado.
- El PR trae migración, rollback, script, manifest 14, runbook y app; NO está desplegado nada, y el cierre dice qué debe desplegar Dan y en qué orden con una línea `Despliegue para Dan:` (migración g41_01 en staging y producción, luego Worker v14 en ambos gateways). No es `BLOQUEANTE`: la app declara la versión más baja entre la suya y la del Worker, así que sin el despliegue todo sigue como hoy.

## Reglas de siempre
- Es lógica con tests unitarios: un solo simulador como mucho. No hace falta ningún dispositivo físico; no uses el iPhone 14 ni un segundo simulador.
- Pipeline serial: limpia sims muertos y DerivedData de sesiones cerradas; compila con `xcodebuild -jobs 2` sin simulador booteado; bootea 1 simulador; corre los tests; apágalo y bórrale los datos. No solapes compilación, simulador y pruebas. Antes de compilar mira la carga de la máquina.
- Pruebas de interfaz: no deberían hacer falta. Si las corres: solo las que toca el cambio, suite completa una sola vez al final, si una falla 2 veces por timeout anótala como inestable y sigue, tope 30 min, ninguna espera de más de 3 min sin escribir avance.
- Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y limpia los simuladores que usaste; quita tu worktree tras el merge. No lo preguntes.
- Arranca sobre `origin/2.3.1`, sin esperar a otros PR; un solo fetch y rebase antes de abrir tu PR.
- Commits y PR sin firma de IA. Si encuentras algo nuevo, ticket y card propios.
- No inventes accesos, credenciales ni decisiones de seguridad: si falta algo así, `BLOQUEANTE:`. Lo menor y reversible lo decides y lo anotas.
- Al terminar: PR a `2.3.1` en auto-merge y cierra apenas el CI esté en marcha, sin esperar el verde.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Despliegue para Dan:», «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones (resueltas en semi, sin preguntar: ninguna es de producto ni de acceso)

- **¿Sigue sin existir?** Medido sobre `origin/2.3.1` = `e23e25b445`: ni `brand_logo_id` ni `brandLogoID` en `Yala/Services/CloudSync`, `qa/cloud`, `supabase-staging.ddl`, `capability_manifest.json` ni `gateway/src`. `g41` libre. → se hace.
- **Molde:** `custom_logo_ref` (v7) para la entidad y `chosen_group_id` (v13) para la versión: apunte POR FILA (una sola columna), reemisión solo de lo apuntado.
- **Apunte en el drain:** como v7/v13 — `DeltaEmitter` apunta solo con valor; `CloudSyncEngine` apunta también al volver a automático (`nil`), o el servidor se quedaría con el elegido.
- **Apply:** `Apply.textOpt` — con la key presente manda el servidor, también con NULL. No toca `customLogoData` ni `customLogoRef`: la foto propia gana al pintar (`PagoLogoComercio.logo(for:)` mira la foto primero), así que no hace falta regla nueva de convivencia.
- **Columna:** `text` nullable, sin CHECK (los ids del catálogo crecen con cada versión de la app; un CHECK rechazaría ids nuevos en clientes nuevos). Grants heredados. Medido: `yala_mcp_reader` lee `scheduled_payments` con grant de TABLA (`mcp0_01_readonly_role.sql`), no por columna como `inbox_drafts`, así que la columna le llega igual que `custom_logo_ref` hoy; es un id de logo, inocuo. El §2 lo comprueba en ese sentido (no aborta por eso, a diferencia de g40_01).
- **Tests nuevos:** `YalaTests/LogoCatalogoNube/LogoCatalogoNubeSyncTests.swift`, unitarios con stores en disco (molde `BandejaGrupoGuardadoSyncTests`). Se actualiza `AccountLineSyncTests` (nivel 14 y mapa de `since`).
- **Fuera:** vistas, textos, `.ckdb`, CloudKit, despliegues.
