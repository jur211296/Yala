Yala
# Compartido: tu registro respeta la categoría que elegiste y sigue la nueva del grupo si no la tocaste (regla A)
---
toca: Yala/App/Logic/BridgedEditPolicy.swift, Yala/App/Logic/GroupBridgeEditedAccountLogic.swift, YalaTests/CompartidoCategoriaElegida/, tickets/backlog/2026-12-03-compartido-categoria-elegida-por-ti.md, tickets/done/2026-12-03-compartido-categoria-elegida-por-ti.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/hallazgos-2-3-1-lote-e-permiso-y-bandeja
---

## Contexto
Jürgen decidió el 3-dic (comentario en la card «Compartido: ¿tu registro sigue la categoría nueva al editar un gasto de grupo?») la **opción A**. Hallazgo origen: h-73dcbb8c98, sacado del lote E.

Hoy, si alguien cambia la categoría de un gasto compartido (en «Editar» o desde otro teléfono), tu registro conserva la vieja, porque el puente nunca pisa una categoría ya puesta. La regla deseada es: **si la categoría la elegiste tú, se respeta; si vino del grupo sin que la tocaras, tu registro sigue la nueva.** Hoy Yala no guarda de dónde salió la categoría de tu registro.

Opción A: marcar en tu registro si la categoría la elegiste tú, con un **campo nuevo sincronizado** (esto implica un cambio de esquema de iCloud/CloudKit), y seguir la nueva categoría solo si no la tocaste. Debe cubrir tanto el «Editar» en tu teléfono como los cambios que llegan de otros miembros.

## Qué se pide
0. Paso 0: localiza los archivos exactos (modelo del registro, esquema de CloudKit, puente `BridgedEditPolicy` y `GroupBridgeEditedAccountLogic`, lugar donde se elige la categoría) y compruébalos con `mirar` contra las sesiones vivas y la cola. Lista las rutas exactas que vas a tocar en el cierre. No toques carpetas enteras de `Yala/` ni de `YalaTests/`.
1. Diseña el campo mínimo (por ejemplo «categoría elegida por el usuario», opcional) y su comportamiento con datos viejos: sin el campo, el registro cuenta como «no la elegí», salvo que ya sea distinta de la del grupo, en cuyo caso lo conservador es no cambiarla. Decide lo menor y anótalo en «Decidido sin consultar».
2. Implementa la regla en el puente y en el «Editar» propio, con pruebas del puente en `YalaTests/CompartidoCategoriaElegida/` que fijen los casos: la elegiste tú y llega otra del grupo (se respeta), no la tocaste y llega otra (sigue la nueva), registro viejo sin campo, y edición en tu teléfono.
3. Sigue el precedente de la cuenta (card 8933) para el estilo de la regla donde aplique.

## Límites duros
- **NO despliegues el esquema de CloudKit a producción ni cambies el ambiente de producción.** Prepara el cambio de esquema para el ambiente de desarrollo y déjalo documentado paso a paso. El despliegue a producción lo decide y hace Jürgen. Si el PR no puede mergearse sin ese despliegue, dilo claro en el cierre (con el orden exacto: desplegar esquema, luego liberar) y deja una card «Espera decisión».
- Los archivos `.ckdb` sin commitear de Jürgen en ~/Yala no se tocan, ni se descartan ni se sobrescriben, sin su permiso explícito. Si el cambio de esquema choca con ellos, para y avisa con `BLOQUEANTE:`.
- Toca dinero/nube/migraciones: pasa por el revisor con checklist y pide a la nube el peor caso (dos teléfonos que editan a la vez).

## Cómo trabajar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`. Parte de `origin/2.3.1` ya con el lote E mergeado (esta sesión espera al lote E porque tocan los mismos archivos del puente).
- Antes de tocar nada, confirma el hallazgo contra el código actual de 2.3.1. Todo ticket lleva card: la de esta decisión ya existe (enlázala).
- Si algo es visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia, listadas en el cierre.
- Sin firma de IA en commits ni PR. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no, y por qué espera el despliegue de esquema). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), el paso a paso del despliegue de esquema para Jürgen y el informe como Página.

## Paso 0 (resuelto por la sesión, nocturna, sin preguntas)

- **Hallazgo confirmado en `origin/2.3.1`** (con el lote E dentro): las tres pasadas que conservan tu registro
  (`GroupTransactionBridge`: Caso A preserve+update, `bridgeVirtualOnly`, `createCaseBVirtualMyShare`) solo rellenan una
  categoría vacía (`GroupDraftFinalizationLogic.shouldFillPreservedSubcategory`); nunca siguen una nueva.
- **Campo mínimo, decidido:** `TransactionItem.subcategoryFromGroupID: String?` = la categoría (por `Subcategory.shortcutID`)
  que **el grupo** le puso a tu registro. No «la elegí yo», sino «lo que puso el grupo»: si tu registro sigue teniendo esa,
  no la tocaste y sigue la nueva; si tiene otra, la elegiste tú —por cualquier vía: Editar, Bandeja, edición múltiple, mover
  categoría, un teléfono con una versión vieja— y se respeta. Así ningún sitio de edición necesita marcar nada (hay más de
  40 que escriben `subcategory`). Solo lo escribe el puente.
- **Datos viejos:** sin el campo, no se cambia (lo conservador del encargo). Si en una pasada tu registro ya tiene la del
  grupo, se apunta y desde ahí la sigue.
- **Cubre** el Editar del gasto en tu teléfono y lo que llega de otros (la regla no mira de dónde viene la pasada), Caso A y
  Caso B, y al rehacer el registro en otra cuenta y moneda (card 8933) la categoría que elegiste viaja con él.
- **Sincronizado:** iCloud `CD_subcategoryFromGroupID STRING` en los `.ckdb` de desarrollo (producción en
  `pendingProductionDeploy`); Modo Nube `tx_items.subcategory_from_group_id` text, `since: 12`, manifest v12, apunte y
  reemisión al subir de versión, DDL de staging y migración `qa/cloud/g39_01_*`. **Nada se despliega**: CloudKit Production,
  la migración y el Worker los hace Jürgen (o Dan con su OK) antes de publicar; el PR puede mergearse antes (la app declara
  la versión que anuncia el Worker, y `asc-preflight` frena la subida mientras haya campos pendientes de Production).
- **No se tocan** `BridgedEditPolicy` ni `GroupBridgeEditedAccountLogic`: la regla nueva vive en su propio fichero
  (`GroupBridgeChosenCategoryLogic`, estilo de la card 8933). Las patas derivadas de la receta (Grupos B) siguen como hoy.
- **Rutas:** `Yala/Models/TransactionItem.swift`, `Yala/App/Logic/GroupBridgeChosenCategoryLogic.swift` (nuevo),
  `Yala/Services/Groups/GroupTransactionBridge.swift`, `Yala/Services/CloudSync/{SyncCapability,EntityEmissionMap,
  EntityApplyMap,DeltaEmitter,CloudSyncEngine,AccountLinkReemit}.swift`, los dos `Cloudkit Schemas/*-development.ckdb`,
  `capability_manifest.json`, `supabase-staging.ddl`, `qa/cloud/g39_01_*`, `gateway/test/{config,manifest.capability}.test.ts`,
  `YalaTests/CloudSync/{AccountLineSyncTests,PersonalCloudKitSchemaParityTests}.swift`, `YalaTests/CompartidoCategoriaElegida/`,
  `qa/coverage-index.json`, el ticket y `docs/TICKETS.md`, y la regla de `swiftdata-cloudkit.md`.
