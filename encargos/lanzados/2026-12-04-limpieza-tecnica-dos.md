Yala
# Limpieza técnica 2.3.1 (segunda tanda): textos de importación sin uso, avisos de Swift 6, runbook del gateway, comentarios de Yala web y topes de tiempo del CI
---
toca: Yala/Resources/*.lproj/Localizable.strings, Yala/App/Models/ChatAssistantModels.swift, Yala/App/Logic/OnboardingAccountChoiceLogic.swift, gateway/RUNBOOK.md, Web/wrangler.jsonc, .github/workflows/qa.yml, YalaTests/HallazgosLimpiezaDos/, tickets/backlog/2026-12-04-hallazgos-limpieza-tecnica-dos.md, tickets/done/2026-12-04-hallazgos-limpieza-tecnica-dos.md, docs/TICKETS.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/publicar-2-3-en-1-0-y-borrar-la-rama-2-3
---

## Contexto
Jürgen aprobó el 4-dic («Encola lo que recomiendes») esta limpieza, sin cambio visible, salida de los cierres de 2.3.1:
1. (h-6c45821dee) Tres textos de importación (completado, error y continuar) solo los usaba la vista de resultado del import (`ImportResultOverlay`, retirada por el lote C, PR #1305); quedan sin uso en los 16 idiomas. **Solo si** `ImportResultOverlay` ya no existe en `origin/2.3.1` (el PR 1305 estaba en conflicto el 4-dic): si todavía existe, deja este punto fuera con su card y dilo en el cierre.
2. (h-6b7eafcd72) La familia de avisos de concurrencia de Swift 6 sigue en otros seis tipos que usan las pruebas: adjuntos y borradores del chat, invitaciones pendientes, elección de cuenta del onboarding, fases del cierre de sesión y plazo de adopción de cuenta. Arréglalos sin cambiar el comportamiento (aislamiento, `Sendable` o anotación de actor) y demuestra con el compilador que el aviso desaparece y que no aparece otro.
3. (h-9cce4eed91) Varios «Pendiente» del runbook del gateway (`gateway/RUNBOOK.md`) ya parecen desplegados: Grupos v4, correo del banco, medio de pago en texto, recibos de grupo. Comprueba cada uno con evidencia (manifest del gateway, commits, `qa/cloud`) y actualiza solo los que se confirmen; no marques nada como desplegado por suposición.
4. (h-0b7ec7a062) Los comentarios de la configuración de Yala web (`Web/wrangler.jsonc`) siguen diciendo que producción no está desplegada y que Grupos solo está en staging. No es verdad desde el 16-nov. Solo comentarios; ningún valor.
5. (h-1a7de9ce4b) Los jobs `changes` y `coverage-index` de `.github/workflows/qa.yml` no tienen `timeout-minutes` (heredan 360). Ponles un tope razonable medido con los tiempos recientes de esos jobs en Actions (p. ej. 3 veces el p95, redondeado).

## Qué se pide
0. Paso 0: localiza los archivos exactos de los seis tipos del punto 2 y de las claves del punto 1 (con `grep` en app, pruebas, widgets y extensiones) y lista en el cierre las rutas que tocaste. No toques carpetas enteras de `Yala/` ni de `YalaTests/`.
1. Lote de 4 a 5 arreglos en UN PR y UN cierre, con una prueba o comprobación que fije cada uno (claves sin referencias en los 16 idiomas, compilador sin el aviso, tope puesto en el workflow).
2. Los textos nuevos o borrados siguen el procedimiento de localización del repo (`add-l10n-key.sh` y el equivalente de borrado; sin reordenar claves).

## Qué NO hay que tocar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`.
- Esta sesión espera a que cierre la que publica 2.3 en 1.0 y borra la rama 2.3 (ambas tocan `qa.yml`): parte de `origin/2.3.1` ya con esos cambios.
- No cambies valores de `wrangler.jsonc`, ni despliegues el gateway ni la web.
- No toques `.github/workflows/` fuera de los dos `timeout-minutes`.

## Cómo se sabe que esta bien
Compilación de `Yala Dev` sin los avisos de los seis tipos (y sin avisos nuevos); ninguna clave de los tres textos con referencias vivas; `gateway/RUNBOOK.md` solo cambia donde hay evidencia; `qa.yml` válido con los dos topes (`actionlint` si está disponible); suite unitaria en verde.

## Cómo trabajar (común)
- Antes de tocar nada, confirma CADA punto contra el código actual de `origin/2.3.1` (revisa commits, PR mergeados y cards done: otra sesión pudo resolverlo). Lo que ya no pase, no lo toques: anótalo en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` (los ids van entre paréntesis).
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo y una prueba que fije el comportamiento. Si un punto resulta grande o pide una decisión de producto, diseño o privacidad, déjalo fuera con una card «Espera decisión» (con las opciones) y dilo en el cierre; no lo adivines.
- Si un arreglo toca dinero, nube, migraciones, fechas o formularios, pasa por el revisor con checklist.
- Cualquier cambio visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia del lote, listadas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala (si el trabajo choca con ellos: para y avisa con `BLOQUEANTE:`). Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Arranca sobre `origin/2.3.1`. Un solo rebase antes del PR, con el simulador apagado; un solo build y un solo arranque del simulador.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de puntos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 — decisiones (resueltas en autónomo, modo semi, 4-dic)

Base: `origin/2.3.1` (`a6e84f422`), con el cierre de 2.3 en 1.0 ya dentro.

1. **Textos de importación (h-6c45821dee): fuera, con card.** `ImportResultOverlay` sigue en `origin/2.3.1`
   (`Yala/App/Views/Import/ImportIntroSheet.swift`); el PR del lote C que la retira está en conflicto. Medido en esa rama:
   tras retirarla, `import.completed` e `import.error` quedan sin uso, pero `import.continue` NO (lo usa el botón de una
   alerta de la misma hoja). Card creada con los dos textos.
2. **Swift 6 (h-6b7eafcd72): los seis tipos que nombra el encargo, no la familia entera.** El compilador da ~170 tipos con
   el mismo aviso; arreglarlos todos excede el lote. Medidos en `build-for-testing` de `Yala Dev`:
   `ChatAttachment` y `ChatTransactionDraft` (Codable, `ChatTransactionDraftTests`), `PendingJoinEntry` (Codable,
   `PendingJoinEntryBackCompatTests`), `OnboardingAccountChoice` (Equatable), `CloudSessionSignOut.Phase` (Equatable) y
   `CompleteAccountAdoptPending.ttl` (leído desde `decide`, nonisolated). Arreglo: `nonisolated` en la declaración, molde
   del lote C. Sin cambio de comportamiento: son valores y una constante.
3. **Runbook (h-9cce4eed91): cinco pendientes retirados con evidencia**, los cuatro del encargo más el registro de tokens
   (misma evidencia): medición del 3-dic (los dos entornos = `acc384c18`), `/config` con `groupsManifestVersion: 4`,
   guard de columnas en producción OK, `wrangler d1 migrations list` sin pendientes, MX de `yalainbox.com` y el ticket del
   24-nov con correos reales al Worker de producción. Se queda el pendiente de 2.3.1 (IA de la Bandeja): `/config` no
   publica `bandejaIA`.
4. **Comentarios de Yala web (h-0b7ec7a062): `webapp/wrangler.toml`, no `Web/wrangler.jsonc`.** «Yala web» es
   app.yala-app.pe (`webapp/`). Los de `Web/wrangler.jsonc` (la web pública) siguen siendo ciertos: yala-app.pe la sirve
   aún Vercel (`x-vercel-id`). Evidencia: `tickets/done/2026-11-16-yala-web-produccion-subir.md`, commit del gateway
   «Grupos de Yala web encendido en producción» y app.yala-app.pe respondiendo. Solo comentarios.
5. **Topes del CI (h-1a7de9ce4b): ya resuelto.** `changes` y `coverage-index` tienen `timeout-minutes: 10` desde el
   21-nov (commit «unit en tres tandas…»). No se toca `qa.yml`.
6. Prueba: `YalaTests/HallazgosLimpiezaDos/` (valores en contexto nonisolated + source-scan). Ticket en `done` y fila en
   `docs/TICKETS.md`, al final tras el rebase. Sin cambio visible: no hay capturas.
