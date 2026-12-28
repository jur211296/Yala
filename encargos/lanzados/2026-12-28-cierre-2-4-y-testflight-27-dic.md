Yala
# Cierre de Yala 2.4 y nueva subida a TestFlight
---
card: YAL-793
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
pruebas-pesadas: si
depende: Yala/barrido-qa-2-4-tras-cola-27-dic
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-10/, tickets/done/2026-12-27-cierre-2-4-y-testflight-27-dic.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Última sesión de la cola. Arranca cuando cierre el barrido `Yala/barrido-qa-2-4-tras-cola-27-dic`.
- Receta: `docs/qa/testflight-2-4-build-9/inventario.md`, sus notas, `tickets/done/cierre-2-4-y-nueva-subida-testflight.md` y `docs/RELEASE-CHECKLIST-2.1.md`. No la reinventes.
- Hoy `origin/2.4` tiene `CURRENT_PROJECT_VERSION = 9`. El siguiente número lo da `asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS`; si no es 10, usa el que dé `asc` y nombra la carpeta con ese número.
- Lee primero `tickets/done/2026-12-27-barrido-qa-2-4-tras-cola-27-dic.md`. Si el PR del barrido todavía está abierto y el informe no está en `origin/2.4`, léelo desde su rama con `git show origin/encargo/2026-12-27-barrido-qa-2-4-tras-cola-27-dic:tickets/done/2026-12-27-barrido-qa-2-4-tras-cola-27-dic.md` (haz `git fetch` antes).
- Esta sesión es la excepción de cierre: recoge los PR abiertos de 2.4 y deja `2.4` verde antes de subir.

## Qué se pide

1. Si el barrido dice «La subida puede seguir: no» o dejó un `BLOQUEANTE:` crítico, detente y repórtalo como `BLOQUEANTE:`.
2. Revisa los PR abiertos contra `2.4`. Para cada uno que deba entrar: resuelve conflictos en su rama sin perder commits, clasifica rojos (falso: re-run; real: arreglo chico en su rama) y activa el auto-merge. Espera a que entren revisando cada pocos minutos y escribiendo avance. Si uno no puede entrar, déjalo fuera y explícalo. El borrador #1695 del video demo no frena la build.
3. Comprueba que el último commit de `origin/2.4` está en verde y que SENTRY_DSN es válido (sin imprimirlo).
4. Inventario en `docs/qa/testflight-2-4-build-10/inventario.md` con los PR desde la build 9.
5. Despliegues previos, solo lectura: iCloud, Supabase y gateway. Si falta algo en producción que la app necesita, `BLOQUEANTE:`. Lo que no frena la app (canales del correo, ofertas de Pro, guías web) va anotado para Dan.
6. `MARKETING_VERSION = 2.4` y `CURRENT_PROJECT_VERSION` igual en todos los bloques.
7. Archiva con `asc xcode archive` y firma automática (`-allowProvisioningUpdates`), corre `bash scripts/asc-preflight.sh <ruta-al-.xcarchive>` y sube con `asc xcode export --wait`. Confirma versión y build en la app y extensiones, firmas, dSYM en Sentry, grupo «Test interno» y estado VALID.
8. Notas «Qué probar» en español neutro en `docs/qa/testflight-2-4-build-10/notas-que-probar.txt` y pégalas en TestFlight (es-MX).
9. Registro en `tickets/done/2026-12-27-cierre-2-4-y-testflight-27-dic.md` y un PR contra `2.4`.

## Qué NO hay que tocar

- No envíes a la tienda ni a grupos externos.
- No despliegues gateway, web, conector ni Supabase; nada en el esquema de iCloud de producción.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- La nueva build de 2.4 está procesada en TestFlight para el grupo interno, con Sentry activo y preflight en OK.
- O no se subió por un `BLOQUEANTE:` real, explicado.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Fuera del paso de recoger los PR pendientes descrito arriba, no esperes el CI ni el merge de otro PR; antes de abrir el tuyo, `git fetch` y un solo rebase sobre `origin/2.4`.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi. La única que cambia el contenido de la build (D2) se consultó al bot.

**D0 · Tamaño** → un PR: número de build, inventario, notas y registro.

**D1 · Base de la build** → `origin/2.4` con lo que midió el barrido, más el número 10 (lo da `asc`).

**D2 · ¿Espera a YAL-794 (tarjeta de tipo de cambio con «X»)?** → no, confirmado al consultar. Se decidió y encoló hoy, después de la
cola que termina en esta subida; el barrido no la midió. Va en la siguiente build, cuando su PR esté en `2.4`.

**D3 · #1744 (guías web)** → no cambia la app. Entra por su auto-merge; se archiva mientras tanto y se comprueba que la app es la misma.

**D4 · Pruebas** → no se repite la suite: el barrido la corrió entera hoy sobre el mismo código de la app. Aquí, el gate de lo que toca
el diff (número de build y documentos) y el archivado en Release.
