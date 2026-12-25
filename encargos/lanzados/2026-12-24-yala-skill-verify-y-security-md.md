Yala
# Dar a Yala una comprobación corta por zona y su SECURITY.md
---
card: YAL-737
cierre: cierra-sola
esfuerzo: medium
release: no
escrito: 2026-12-23
depende: Yala/cierre-2-4-y-testflight
toca: .claude/skills/verify/, SECURITY.md, tickets/done/yala-skill-verify-y-security-md.md
---

Escrito: 2026-12-23. Jürgen lo aprobó ese día con Dan, a partir de la auditoría de prácticas de Boris Cherny (https://claude.ai/artifact/LWioifNGuFZSKG7G4ME6FZ, PR #236 de casa), y en su 1:1 aceptó el orden propuesto (t2562u): **después del cierre de 2.4 y la subida a TestFlight**.

## Contexto

Jürgen aprobó que Claude pueda comprobar su trabajo en Yala antes de cada commit y que el repo tenga su política de seguridad. Hoy no existe ninguna de las dos (existe `.claude/commands/verify-ios.md`, que puedes tomar como punto de partida sin borrarlo si algo lo usa). La plantilla de la skill `verify` es la de casa del 17-dic.

## Qué hay que hacer

1. Crea la skill `verify` en `.claude/skills/verify/` con una receta corta por zona: app, web, gateway y conector MCP, usando la plantilla de casa del 17-dic.
2. Escribe `SECURITY.md` en la raíz, enlazando lo que ya existe (por ejemplo `docs/audit/AUDIT-security.md` y las reglas vigentes) sin duplicarlo, y diciendo cómo reportar un problema de seguridad.
3. Nota del trabajo en `tickets/done/yala-skill-verify-y-security-md.md`.

## Qué NO hay que tocar

- El código de la app, la web y los servidores, y las pruebas que ya existen.

## Cómo se sabe que está bien

Cada receta detecta un error puesto a propósito y corre rápido; `SECURITY.md` dice cómo reportar un problema y enlaza las reglas vigentes. PR en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi sin consultar (ninguna vital): se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: una skill con dos scripts, `SECURITY.md` y la nota.

**D2 · ¿Skill de solo texto o con scripts?** → Un `SKILL.md` corto y dos scripts, `servidor.sh` y `app.sh`.
Por qué: arrancar un Worker a mano deja `workerd` vivo con el puerto tomado y la corrida siguiente mira el código viejo
(pasó aquí). Alternativa descartada: comandos sueltos en el markdown, que cada sesión copiaría a su manera.

**D3 · ¿Qué es «web»?** → Las dos: `Web/` (yala-app.pe) y `webapp/` (Yala web). `panel/` queda fuera: no la pide el encargo.

**D4 · ¿La receta corre también tipos y pruebas?** → Sí en los servidores (3-14 s en total). En la app no: eso es `/gate`.

**D5 · ¿Contra qué configuración?** → Local, con secretos de mentira. El gateway con `ENFORCE=enforce`, como producción:
staging corre en `observe` y no enseña a un cliente que no manda App Attest.

**D6 · ¿Qué pasa con `/verify-ios`?** → Se queda: lo citan `CLAUDE.md`, `gate.md` y `docs/EXECUTION-RULES.md`, y solo compila.

**D7 · ¿A dónde se reporta un fallo de seguridad?** → `admin@yala-app.pe`, el contacto ya publicado en la web. El reporte
privado de GitHub está apagado (medido) y encenderlo es un ajuste del repo que decide Jürgen.
