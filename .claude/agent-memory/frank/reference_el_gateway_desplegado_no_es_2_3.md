---
name: el-gateway-desplegado-no-es-2-3
description: Antes de desplegar el gateway, lee el mensaje de `wrangler deployments list`: staging y producción pueden correr una base armada a mano, no 2.3 HEAD.
metadata:
  type: reference
---

El 28-nov-2026 staging y producción corrían «537c9b20b + solo src/mail, push/register, serverCanary, index de a071a00b2e»,
a propósito sin los cambios de Compartido que 2.3 ya tenía (`groups/rpc.ts`). Desplegar desde el worktree habría subido
esos cambios sin autorización.

**Cómo se hizo bien:** `git archive <base> gateway mcp shared-core capability_manifest.json group_capability_manifest.json`
en el scratchpad, superponer los ficheros que nombra el mensaje del despliegue vigente, añadir SOLO tu fichero,
`diff -rq` contra el worktree (debe diferir solo en lo excluido), symlink de `node_modules` y `npm run deploy:<env> --
--message "<base + qué añadiste + vuelta atrás>"`. En la base armada, la suite del gateway da rojos que leen ficheros
fuera de `gateway/` (Swift, web, qa): no son del código; la suite completa se corre en el worktree.

**Por qué:** el mensaje del despliegue es la única fuente de qué está vivo. Relacionado: [[verificar-prod-del-gateway-con-token-acunado]].
