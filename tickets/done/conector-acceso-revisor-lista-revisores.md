---
id: conector-acceso-revisor-lista-revisores
status: done
area: "conector de IA, postulación a la tienda de ChatGPT"
created: 2026-12-21
updated: 2026-12-21
source: "Jürgen, 21-dic-2026: aprobó las 4 opciones recomendadas de la postulación a la tienda de plugins de ChatGPT (cuenta demo A). Card YAL-657"
---

# Conector: acceso de revisor con correo y contraseña, solo para la lista de revisores

## Qué se pidió
OpenAI revisa un plugin con login usando una cuenta de correo y contraseña sin 2FA. El conector de producción solo
deja entrar con Apple o Google. Se pidió un acceso con contraseña en producción limitado a los correos del secreto
`REVIEWER_EMAILS`, sin cambiar nada cuando el secreto no está.

## Qué se entregó (solo código; nada desplegado)
- **`REVIEWER_EMAILS`** (`mcp/src/env.ts`): secreto opcional del Worker, correos separados por comas, espacios o
  saltos de línea. Va con `wrangler secret`; no está en `wrangler.toml`.
- **Producción con correos en la lista**: la pantalla de inicio enseña «Reviewer sign-in» plegado debajo de Apple y
  Google (`mcp/src/pages.ts`). `POST /oauth/consent` normaliza el correo (recorta, minúsculas) y lo compara exacto con
  la lista. Fuera de la lista: la misma respuesta que una contraseña mala (401, «Email o contraseña incorrectos ·
  Incorrect email or password.»), sin llamar a Supabase. Dentro: `passwordLogin` y `approveWithWebSession`, como staging
  (`mcp/src/authorize.ts`, `reviewerLogin`). Las pantallas de error (sin nube, Apple/Google cancelado) conservan el
  formulario.
- **Producción sin la lista (o vacía)**: igual que antes: sin formulario y 403 al POST con contraseña.
- **Staging**: sin cambios, tenga o no `REVIEWER_EMAILS`.
- **Log**: `mcp_autorizacion` con `motivo: acceso_revisor` y `resultado` `revisor_permitido`,
  `revisor_fuera_de_lista`, `revisor_credenciales_incorrectas` o `revisor_supabase_caido`. Sin correo ni contraseña.
- **Runbook** (`mcp/RUNBOOK-produccion.md`, «Cuenta de revisor para la tienda de ChatGPT»): los siete pasos posteriores
  para Dan con OK de Jürgen (proveedor de correo de Supabase, cuenta demo, siembra, secreto, despliegue, comprobación,
  credenciales fuera del repo) y su marcha atrás.
- **`mcp/openai-plugin/README.md`**: las cuatro decisiones aprobadas (A) y la dependencia de la cuenta demo.
  `plugin.json` sin cambios.

## Archivos fuera del `toca:`
Aprobados por Jürgen (opción A de la consulta, 21-dic-2026):
- `shared-core/src/egress.ts`: la lista cerrada de salidas a Supabase bloqueaba `grant_type=password` fuera de staging
  (regla `stagingOnly`), así que el acceso de revisor no podía funcionar. Ahora sale en staging, o en producción solo si
  `REVIEWER_EMAILS` tiene al menos un correo; el gateway, sin `ENVIRONMENT`, sigue cerrado. El correo exacto lo filtra
  `authorize.ts` antes de llamar, así que no se añadió un doble candado en la lista de salidas.
- `mcp/test/hardening.test.ts`: la prueba que fija esa regla.

## Cómo se probó
`cd mcp && npm ci && npm run typecheck && npm test`: 21 ficheros, 390 pruebas en verde. Nuevas: producción sin secreto
(y con secreto vacío) igual que hoy; con secreto, formulario presente bajo Apple y Google; correo de la lista entra y
llega al permiso; correo fuera de la lista no entra y no llama al endpoint de contraseña; contraseña mala vuelve al
formulario con el mismo HTML que el correo fuera de lista; mayúsculas y espacios no cambian el resultado; sin
comodines ni dominios; staging igual con el secreto puesto; Apple sigue entrando y el reintento tras cancelar conserva
el formulario; la lista de salidas en producción con y sin `REVIEWER_EMAILS`. No se corrió `test:e2e`.

## Riesgos y lo que queda fuera
- Un correo fuera de la lista responde algo más rápido (no va a Supabase): lo pide el encargo; `RL_BROWSER` acota la
  enumeración por IP.
- Supabase de producción tenía `external_email_enabled: false` el 22-nov: si sigue así, encenderlo es un cambio de
  seguridad que necesita OK explícito de Jürgen (paso R1 del runbook).
- No hay script de siembra de la nube de producción: el runbook deja el SQL de solo inserción para escribirlo contra el
  esquema del día.
- El token de dominio y el envío en el portal de OpenAI no son parte de este ticket.
