Yala
# Arreglar el freno de archivos con claves y el control de firmas de IA en la rama 2.4

---
cierre: cierra-sola
esfuerzo: high
release: no
card: YAL-699
escrito: 2026-12-22
toca: .claude/settings.json, qa/scripts/ci-atribucion-commits.sh, qa/scripts/ci-atribucion-commits-test.sh, .githooks/commit-msg, tickets/done/freno-claves-y-firmas-2-4.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolar el orden del repo ese día («Orden del repo: que recomiendas? encola»). Van en esta sesión los dos controles que no cumplen su función; los otros puntos del orden del repo van en sesiones aparte porque tocan otros archivos y son más largos.

## Contexto

La auditoría de instrucciones de Yala (PR #1642) dejó anotados dos controles rotos:

1. **El freno de archivos con claves no se activa nunca.** En `.claude/settings.json`, el hook de antes de `git commit` dice: `grep -qE '\.(env|pem|key)$'`. Dentro de esas comillas simples, `\` es una barra invertida literal, así que busca un punto escapado que nunca aparece en un nombre de archivo. El filtro está mal escrito y nunca frena nada. Compruébalo tú.
2. **El control que rechaza firmas de IA no cubre 2.4.** `qa/scripts/ci-atribucion-commits.sh` excluye lo ya publicado con `PROTEGIDAS="${ATRIBUCION_PROTEGIDAS:-2.2 2.3.1 1.0}"`: la rama activa, `2.4`, no está en la lista, aunque es la rama por defecto desde el 9-dic. Así, un commit que ya entró en `2.4` con firma puede quedar fuera de la revisión en algunos casos, o al revés, commits de `2.4` ya publicados pueden hacer fallar un PR. Mide qué pasa hoy con casos de prueba antes de cambiar nada.

## Qué se pide

1. Corrige el filtro del freno de archivos con claves para que frene de verdad los archivos sensibles (`.env`, `.env.*`, `*.pem`, `*.key`, `*.p8`, `*.p12`, `Secrets.xcconfig` y parecidos), sin frenar `.env.example`, `Secrets.xcconfig.template` ni archivos de código que solo se llaman parecido. Si conviene, muévelo a un guion propio con su banco de pruebas.
2. Haz que el control de firmas trate `2.4` como rama protegida igual que las demás, y ajusta su banco de pruebas (`qa/scripts/ci-atribucion-commits-test.sh`) con casos de `2.4`.

## Qué NO hay que tocar

- Los patrones de qué cuenta como firma de IA en `.githooks/commit-msg`, salvo que sea imprescindible, y en ese caso explícalo.
- El resto de hooks y del CI.
- Código de la app.

## Cómo se sabe que está bien

Una prueba o un banco demuestra que el freno bloquea un archivo sensible de prueba (falso) y deja pasar los permitidos. El banco del control de firmas pasa con los casos de `2.4`. PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- No esperes el CI ni el merge de ningún PR ajeno. Si otro PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques.
- No metas claves, tokens ni secretos reales en el repo, ni siquiera de prueba: usa valores falsos con la forma correcta.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni cambies la configuración de GitHub, Supabase o Sentry.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi: lo menor lo decidió la sesión; D2 la autorizó Frank (el bot) el 2026-12-22.

**D1 · ¿Se corrige el patrón, como pide el encargo?** → No era el patrón: se corrige el cableado y se amplía la lista.
Por qué: medido, `\.(env|pem|key)$` casa; el hook no se disparaba (`matcher`) y salía con 1, que no bloquea.
Alternativa descartada: tocar solo el patrón, que habría dejado el freno igual de inútil.

**D2 · ¿Se toca `.githooks/pre-commit`, fuera del `toca:`?** → Sí, una llamada antes del `exec`.
Por qué: el hook de Claude corre antes del comando y no ve `git add … && git commit`. Alternativa descartada: anotar el
hueco y dejarlo.

**D3 · ¿Desde dónde llama el `pre-commit` al guion?** → Desde la carpeta del propio hook.
Por qué: `core.hooksPath` es compartido, y un worktree de una rama vieja no trae el guion: con la ruta del worktree no
podría commitear nada. Alternativa descartada: saltarlo si no existe, que falla abierto.

**D4 · ¿Se quitan `2.2` y `2.3.1` de las ramas protegidas?** → No, solo se añade `2.4`.
Por qué: una rama que no existe se salta sola, y los casos del banco usan `2.2`.
