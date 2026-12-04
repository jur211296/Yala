Yala
# Verificar qué corre el gateway en producción y dejar en un commit el parche que no está en ninguno
---
toca: gateway/RUNBOOK.md, gateway/verificacion-produccion/, tickets/backlog/2026-12-03-verificar-parche-gateway-produccion.md, tickets/done/2026-12-03-verificar-parche-gateway-produccion.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Hallazgo del 22-nov (h-e4385779ad), confirmado por Jürgen el 3-dic: «Producción corre un parche de la sesión de cuenta sola que no está en ningún commit; por eso no se desplegó desde una rama.» Hay que saber con certeza qué código vive hoy en producción y en staging, y dejar ese parche en un commit para que un despliegue futuro desde una rama no lo pierda ni suba cambios no autorizados.
Memoria útil del repo (léela antes): `.claude/agent-memory/frank/reference_el_gateway_desplegado_no_es_2_3.md` (cómo bajar el script desplegado de Cloudflare y compararlo byte a byte con `wrangler deploy --dry-run --outdir`) y `.claude/agent-memory/frank/feedback_verificar_prod_del_gateway_con_token_acunado.md`.

## Qué se pide
1. Lee el mensaje del último despliegue de producción y de staging (`wrangler deployments list`), baja el script vivo de cada uno y compáralo con `origin/2.3.1` y con las ramas/commits que menciona el mensaje.
2. Lista exactamente qué difiere (archivos y líneas) y de qué sesión viene cada diferencia. Distingue lo que es solo ruido de rutas de `node_modules` de lo que es código real.
3. Si hay código real sin commit: recupéralo, ábrelo en un PR contra `2.3.1` solo con ese cambio (con sus pruebas del gateway, ejecutadas en el worktree), y deja en `gateway/RUNBOOK.md` el procedimiento de comparar producción contra una rama. Si el cambio toca archivos fuera de `toca`, declara cuáles en el cierre y limítate a los archivos exactos del diff.
4. NO despliegues ni cambies nada en Cloudflare, producción ni staging, ni hagas migraciones: esta sesión solo lee y compara. El despliegue, si hace falta, lo decide Jürgen aparte.
5. Si producción y 2.3.1 ya coinciden (el parche ya entró por otra vía), di en el cierre con qué commit coincide y cierra el hallazgo como «ya resuelto» con la evidencia.

## Cómo trabajar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`.
- Ticket con su card (enlázala o créala con `tablero`). Los secretos (token de Cloudflare) nunca se imprimen ni se guardan en archivos del repo; usa el token del `wrangler` ya iniciado en la Mini.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Ninguna espera de más de 3 min sin escribir avance. Toma el turno de merge con `turno_merge.py` antes de mergear/empujar.

## Cierre
Cierra sola con /cerrar-total. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), una tabla corta con lo que corre en producción y en staging contra el commit más cercano, y el informe como Página.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo semi): las recomendaciones se dan por buenas. Se discuten en el PR.
> Hechos medidos antes de decidir: producción y staging corren el mismo script (mismo etag), idéntico byte a byte al
> bundle en seco de `acc384c18` salvo rutas de `node_modules`. El parche del hallazgo es la versión `86849564`
> (21-nov): 14 líneas en `PHOTO_SCHEMA` y `TEXT_PARSE_SCHEMA`, todas presentes en lo vivo y en `origin/2.3.1`
> (entraron con `d389ca3c9d` y `400978c4d7`; producción las corre desde un commit desde el despliegue `7002674db`
> del 22-nov 15:05 UTC).

**D1 · ¿Hay PR con un parche?** → No: no hay código sin commit. El hallazgo se cierra como «ya resuelto» con evidencia.
Por qué: lo vivo coincide con un commit de 2.3 que ya está dentro de 2.3.1. Alternativa descartada: un PR vacío «por si acaso».

**D2 · ¿Se deja igualmente el procedimiento de comparar producción contra una rama?** → Sí: sección nueva en
`gateway/RUNBOOK.md` y un script de solo lectura `gateway/verificacion-produccion/comparar.py`.
Por qué: el encargo lo pide en el punto 3 y la medición de hoy tuvo cuatro trampas (token caducado, manifiestos que
copia `sync:manifest`, ruido de rutas de `node_modules`, versiones viejas solo por la API nueva) que un script fija.
Alternativa descartada: solo texto en el RUNBOOK; se repite a mano y se vuelve a tropezar.

**D3 · ¿Se corrige la línea del RUNBOOK que aún dice «la versión que ya corría (`86849564`, con el parche sin commit)»?**
→ Sí, una frase: desde el 22-nov el código sale de 2.3. Por qué: es justo la afirmación que este encargo desmiente.
Los otros «Pendiente» del RUNBOOK que ya parecen desplegados no se tocan: van a «Encontrado».

**D4 · Rama y entrega** → base `origin/2.3.1`, PR contra `2.3.1`, auto-merge en cola. El diff toca `gateway/`, que
compila en CI (job `gateway`): se corre la suite del gateway en el worktree antes del commit.

**D5 · ¿Se despliega o se toca Cloudflare?** → No. Todo es lectura (API de contenido y versiones, `--dry-run`).
