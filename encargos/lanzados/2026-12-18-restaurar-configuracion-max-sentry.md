Yala
# Restaurar la configuración de la Max y que la subida a TestFlight se frene si falta la clave de Sentry
---
toca: scripts/asc-preflight.sh, .claude/worktree-enlaces, qa/scripts/asc-preflight-test.sh, tickets/done/2026-12-18-restaurar-configuracion-max-sentry.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-554
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 08:50 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 y en las máquinas antes de construir.

Autorizado por Jürgen el 18-dic en el chat de Frank (decisión t2469u, recibo `01MA4NSR3YXKJAH76WPP83WEPR`).

Card en Linear (Alta, v2.4): **YAL-554** — Restaurar la configuración de la Max y que la subida avise si falta la clave de Sentry. https://linear.app/yala-pe/issue/YAL-554

## Contexto
El 16-dic a las 05:19 una sesión de CI copió la plantilla sobre `~/Yala/Secrets.xcconfig` de la Max (en los worktrees es un enlace al árbol principal, y pisó el original). Compila igual, pero una build archivada ahí sale sin avisos de errores en Sentry, porque un DSN vacío apaga el SDK a propósito. La build 5 de 2.4 se salvó con una copia propia. El 17-dic el de la Mini estaba intacto y el de la Max seguía pisado (ver `.claude/agent-memory/frank/reference_secrets_de_la_max_pisado.md`, solo lectura). Desde la Mini se llega a la Max por `ssh max`.

## Qué se pide
1. **Restaurar** `~/Yala/Secrets.xcconfig` de la Max desde el de la Mini (comprueba antes que el de la Mini no sea igual a `Secrets.xcconfig.template`, y que el de la Max siga pisado; si ya está restaurado, no lo toques). Guarda antes una copia de respaldo del archivo pisado de la Max fuera del repo. Comprueba que los worktrees de la Max lo enlazan bien. Compara con `cmp` sin imprimir el contenido.
2. **Preflight**: que `scripts/asc-preflight.sh` frene con un mensaje claro si `SENTRY_DSN` queda vacío en el `Info.plist` del archivado. Prueba con un archivado sin DSN (debe fallar) y con uno correcto (debe pasar); si sirve, deja la prueba en `qa/scripts/asc-preflight-test.sh`.
3. **Que no vuelva a pasar**: revisa qué pasos de CI o de sesión copian `Secrets.xcconfig.template` sobre `Secrets.xcconfig` (por ejemplo los workflows de `.github/workflows/` y `.claude/worktree-enlaces`). En CI de GitHub la copia es legítima porque no hay original; el riesgo es una sesión en la Mini o la Max donde el archivo es el original o un enlace a él. Deja una guarda o una nota clara en `.claude/worktree-enlaces` (y donde corresponda) para que nadie copie la plantilla a través del enlace sobre el original. Si el arreglo pide tocar workflows, hazlo solo si es imprescindible y anótalo.

## Qué NO hay que tocar
- No imprimir, registrar, commitear ni subir el contenido de `Secrets.xcconfig`.
- No tocar claves en Sentry ni en App Store Connect.
- No archivar ni subir builds a TestFlight.
- La app iOS y sus pruebas.

## Cómo se sabe que está bien
- En la Max, `cmp ~/Yala/Secrets.xcconfig ~/Yala/Secrets.xcconfig.template` dice que son distintos, y el archivo coincide con el de la Mini (`cmp` por `ssh`), sin mostrar contenido.
- El preflight falla a propósito con un archivado sin DSN y pasa con uno correcto.

## Pruebas y dispositivos
- No compiles la app ni enciendas simuladores salvo que haga falta un archivado de prueba para el preflight; si lo haces, usa datos de marcador y no subas nada. Permiso para un segundo simulador (tope: 2 en la Max, 1 en la Mini) o el iPhone 14 de QA, con sus reglas (solo `Debug-Dev`, `PRUEBA-…` borrados, nunca el iPhone 18 Pro Max personal). No hace falta.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Closes YAL-554`.
- Commits y PR sin firma de IA.
- No despliegues nada ni ejecutes envíos reales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar».
- No toques los `.ckdb` sin commitear de `~/Yala`.
- Al cerrar, crea `tickets/done/2026-12-18-restaurar-configuracion-max-sentry.md` con qué se hizo (sin secretos).
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en semiautónomo, sin preguntar: todas menores y reversibles)

1. **Restaurar la Max**: medido al arrancar — la Max seguía idéntica a la plantilla y la Mini distinta y con DSN. Respaldo del pisado en `~/Claude/entregas/2026-12-18-restaurar-configuracion-max-sentry/respaldo/` (fuera del repo, 700) y copia por `scp` con permisos 600 escrita aparte y movida encima (el `mv` no sigue enlaces). Hecho antes de tocar código.
2. **Criterio del preflight**: el mismo que `ErrorReportScrubLogic.usableDSN` (no vacío, sin `$(`, `https://`, con `@`), para que el preflight y la app digan lo mismo. Nunca imprime el valor.
3. **Prueba**: banco `qa/scripts/asc-preflight-test.sh` con `.xcarchive` falsos (solo un `Info.plist` y un repo de mentira con el fichero de paridad vacío), sin compilar ni simulador. DSN de marcador inventado.
4. **Que no vuelva a pasar**: guarda en `.claude/worktree-enlaces` (nota junto a la línea) y comentario en `pruebas-rapidas.sh` no hace falta (ya dice «cópialo de ~/Yala»). **Workflows no se tocan**: en GitHub no hay enlace ni original, la copia es legítima; el riesgo es reproducirlos en local, y eso lo cubre la nota + el preflight.
