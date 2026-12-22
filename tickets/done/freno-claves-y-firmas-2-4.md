---
id: freno-claves-y-firmas-2-4
status: done
priority: medium
area: "infra, git-hooks"
created: 2026-12-22
updated: 2026-12-22
card: YAL-699
source: "auditoría de instrucciones de Yala (PR #1642), «Encontrado, fuera del alcance»"
---

# El freno de archivos con claves no frena, y el control de firmas no conoce la rama 2.4

## Lo medido (2026-12-22, Claude Code 2.1.356)

**Freno de claves.** El patrón `\.(env|pem|key)$` sí casaba con `.env`, `.pem` y `.key`: el encargo lo daba por mal
escapado y no lo estaba. No frenaba por otras causas:

1. Su `matcher` era `Bash(git commit*)`. `matcher` compara el nombre de la herramienta, así que el hook no se disparó nunca.
2. Salía con 1. Un hook `PreToolUse` solo bloquea con 2: con 1, el commit entra igual.
3. Aun disparándose, corre antes del comando: en `git add x && git commit` el índice todavía está vacío. Y no ve los
   commits de la terminal ni de Xcode.
4. El patrón no cubría `.env.local`, `.p8`, `.p12` ni `Secrets.xcconfig`.

**Control de firmas.** Sin `2.4` en la lista, un PR o un push que trajera un commit firmado ya publicado en `2.4` salía
rojo por algo que ya no se puede reescribir. Un commit nuevo firmado sí se cazaba. Hoy no hay ninguno firmado en `2.4`
que no esté en `1.0`: el fallo estaba latente.

## Resolución

- `qa/scripts/freno-claves.sh`, con su banco `freno-claves-test.sh`. Lo llaman el hook de `.claude/settings.json`
  (`matcher: Bash` + `if`) y `.githooks/pre-commit`, que es el que cubre el punto 3.
- `ci-atribucion-commits.sh` protege también `2.4`; cinco casos nuevos en su banco.
- `verificado-en-commit-test.sh` copia el guion nuevo a su repo de prueba, porque copia el `pre-commit`.

## Lo que queda fuera

- El freno mira nombres de archivo, no contenido: una clave pegada en un `.swift` no la ve.
- `freno-claves-test.sh` no corre en el CI: `qa.yml` estaba fuera del encargo.
- `core.hooksPath` apunta al árbol principal: el freno de git actúa cuando ese árbol tenga el cambio.
