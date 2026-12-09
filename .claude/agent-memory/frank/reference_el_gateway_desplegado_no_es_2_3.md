---
name: el-gateway-desplegado-no-es-2-3
description: Antes de desplegar el gateway, lee el mensaje de `wrangler deployments list`: staging y producción pueden correr una base armada a mano, no 2.3 HEAD.
metadata:
  type: reference
  indice: entorno
  titulo: "El gateway desplegado no es 2.3"
---

El 28-nov-2026 staging y producción corrían «537c9b20b + solo src/mail, push/register, serverCanary, index de a071a00b2e»,
a propósito sin los cambios de Compartido que 2.3 ya tenía (`groups/rpc.ts`). Desplegar desde el worktree habría subido
esos cambios sin autorización.

**Cómo se hizo bien:** `git archive <base> gateway mcp shared-core capability_manifest.json group_capability_manifest.json`
en el scratchpad, superponer los ficheros que nombra el mensaje del despliegue vigente, añadir SOLO tu fichero,
`diff -rq` contra el worktree (debe diferir solo en lo excluido), symlink de `node_modules` y `npm run deploy:<env> --
--message "<base + qué añadiste + vuelta atrás>"`. En la base armada, la suite del gateway da rojos que leen ficheros
fuera de `gateway/` (Swift, web, qa): no son del código; la suite completa se corre en el worktree.

**Comprobar la base byte a byte (29-nov):** `GET https://api.cloudflare.com/client/v4/accounts/<acc>/workers/scripts/yala-gateway-<env>/content/v2`
con el `oauth_token` de `~/.wrangler/config/default.toml` (el de `~/Library/Preferences/.wrangler` caduca y da 401;
`npx wrangler whoami` refresca el bueno). Devuelve multipart: saca la parte `worker.js` y compárala con un
`wrangler deploy --dry-run --outdir` de tu árbol tras normalizar las rutas `worktrees/<nombre>/` de `node_modules`, que
son lo único que difiere. Staging y producción pueden correr el mismo script. Producción aún sin Grupos v4 (falta
`split_groups.is_person`): un 2.3 entero lo para `check-groups-columns-applied.mjs`.

**Desde el 3-dic lo hace un script:** `gateway/verificacion-produccion/comparar.py --env production --env staging --ref <commit>`
(procedimiento en `gateway/RUNBOOK.md`). Una versión anterior sale con `--version <uuid>` (API nueva de Workers,
`?include=modules`); `deployments list` solo enseña 10. Medido ese día: los dos entornos = `acc384c18` (2.3) y el
parche de «cuenta sola» ya estaba en 2.3: la «base armada» del 28-nov ya no es lo vivo. Re-mide antes de fiarte.

**Por qué:** el mensaje del despliegue es la única fuente de qué está vivo. Relacionado: [[verificar-prod-del-gateway-con-token-acunado]].
