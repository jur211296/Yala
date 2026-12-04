Yala
# Arreglar scripts de la flota, pruebas que ensucian el simulador, el aviso de Yala IA y el índice de tickets (lote F de hallazgos)
---
toca: docs/TICKETS.md, YalaTests/HallazgosLoteF/, tickets/backlog/2026-12-03-hallazgos-lote-f-scripts-y-pruebas.md, tickets/done/2026-12-03-hallazgos-lote-f-scripts-y-pruebas.md, ~/.claude/scripts/pull_memoria.py, ~/.claude/scripts/turno_merge.py
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Hallazgos aprobados por Jürgen el 3-dic para 2.3.1 (lote F), salidos de cierres anteriores:
1. (h-f2fab3b980) El script que lleva la memoria al PR (`pull_memoria.py`) compara contra la rama por defecto (2.3), no contra la base real del PR (2.3.1). Debe detectar la base del PR y no asumir 2.3.
2. (h-3e346d9bd8) El script del turno de merge (`turno_merge.py`) dice base 2.3 en un lote de 2.3.1 y no ve los PR abiertos contra 2.3.1. Debe usar la base real de la rama.
3. (h-efee940f62) Unas 30 pruebas unitarias asignan la sesión privada a mano (`hasPrivateSession`, la marca `PrivateSessionMark`, etc.) y ensucian las preferencias del simulador, como ya se arregló en una prueba de «Apuntar pago» en el lote A. Aísla y limpia esas preferencias en todas, idealmente con un ayudante de pruebas común en `YalaTests/HallazgosLoteF/`.
4. (h-ade830b1a8) El aviso del asistente de Yala IA lee una consulta fallida como «nada que reemplazar»; ya pasaba antes. Una consulta fallida no es «no hay nada»: debe distinguirse y no dar un aviso engañoso.
5. (h-d50948a7ca, h-0a040224d4, h-1404875ac5) El contador del índice de tickets (`docs/TICKETS.md`) está desfasado y hay tickets sin fila. Reconcilia el contador y las filas con el disco, y que quede una comprobación automática si ya existe un banco que la admita.

FUERA de este lote: el script de grabación de demos de marketing (h-59dd416bea) es de Lola; no lo toques.

## Cómo trabajar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`.
- Antes de tocar nada confirma CADA hallazgo contra el código actual de `2.3.1` (revisa commits, PR mergeados y cards done). Los que ya no pasen, no los toques: anótalos en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`.
- `pull_memoria.py` y `turno_merge.py` viven en `~/.claude/scripts/` (fuera del repo): arréglalos con prueba y deja el diff en el cierre. No cambies sus opciones actuales; solo el valor por defecto de la base.
- `toca:` está acotado a propósito. Los archivos exactos del punto 3 (las ~30 pruebas) y el del punto 4 se localizan en el Paso 0: antes de editar, lista las rutas exactas, comprueba que ninguna sesión viva (`mirar`) las toca y decláralas en el cierre. No toques carpetas enteras de `Yala/` ni de `YalaTests/`.
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo y una prueba que fije el comportamiento. Todo en UN PR y UN cierre. Si un punto resulta grande o pide una decisión de producto o diseño, déjalo fuera con su card y dilo en el cierre; no lo adivines.
- El punto 4 es visible solo si cambia el texto del aviso: si es así, `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia, listadas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de hallazgos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 — decisiones (resueltas en semi, sin preguntar: ninguna es de producto)

Medido sobre `origin/2.3.1` (17ae5cb48). El worktree nació en `2.3`: `git reset --keep origin/2.3.1` antes de tocar nada.

1. **Memoria al PR (h-f2fab3b980).** El script que compara con la rama por defecto NO es `~/.claude/scripts/pull_memoria.py`
   (ese no compara bases: aparta la memoria y hace `pull --ff-only`), sino `scripts/memoria_al_pr.py` del repo, que usa
   `origin/HEAD` (= 2.3) si no le pasan `--base`. Así lo cita el PR del lote D. → Se arregla `scripts/memoria_al_pr.py`
   (fuera del `toca:`, una función) y su banco `scripts/memoria_al_pr_test.py`. `pull_memoria.py` no se toca.
2. **Turno de merge (h-3e346d9bd8).** Confirmado: sin PR, `base_de` cae en `ramas-base.conf` (Yala → 2.3). → Nueva
   `rama_base_cercana`: entre las ramas de origin sin «/», la que deja menos commits propios por delante (desempate:
   menos por detrás, luego la del .conf). El PR sigue mandando si existe; `--base` igual. Banco nuevo
   `~/.claude/scripts/turno_merge_test.py`. La misma regla se copia en `memoria_al_pr.py` (repos distintos, sin import común).
3. **Pruebas que ensucian la sesión privada (h-efee940f62).** Medido: 28 ficheros de `YalaTests` asignan
   `SessionState.shared.hasPrivateSession` en tiempo de ejecución (lista exacta en el cierre). Asignar persiste la marca
   en `UserDefaults.standard` y, en `false`, borra tres marcas más (testigo del Apple ID, «nació de activar», «Solo
   grupos») y toca la clave del widget en el App Group. El trait de lote A (`.privateSessionCellPinned`) solo guarda la
   marca principal y la fuerza a `true`: no vale para las suites que la ponen en `false`. → Ayudante común nuevo en
   `YalaTests/HallazgosLoteF/`: trait `.privateSessionMarksIsolated` (guarda y restaura las seis claves, re-lee el espejo
   al entrar y al salir), puesto en la `@Suite` que contiene cada asignación. Los cuerpos de los tests no se tocan.
   Escáner que fija el CRITERIO: toda asignación en tiempo de ejecución vive en una suite con un trait de aislamiento.
4. **Aviso de Yala IA (h-ade830b1a8).** Confirmado en `ChatGuidedGroupCreator.openingBalancesToReplace`: el `catch`
   devuelve `[]`. → Consulta con tres resultados (nada / cuáles / falló) y `createOpeningBalance` no guarda si la consulta
   falló, con el texto del formulario (paridad con `GroupOpeningBalanceFormView.askBeforeReplacing`). Sin textos nuevos.
   Corregido al implementar: la confirmación SÍ enseña algo nuevo, pero solo cuando la consulta falla (el texto de error
   del formulario, `chat_guided_debt_replace_unreadable`); el aviso «Reemplazará…» no cambia. Ese estado no sale de
   ninguna semilla (grupo congelado o sin ser administrador dentro del chat guiado) → sin capturas; lo fijan las pruebas.
5. **Índice de tickets (h-d50948a7ca, h-0a040224d4, h-1404875ac5).** Lo arregla el PR del lote C (abierto contra 2.3.1, en
   cola de auto-merge): cuadra el índice y trae `scripts/indice_tickets.py` con banco. → No se duplica aquí. Si al
   cerrar ya entró, se engancha la comprobación al job `coverage-index` (que el gate también corre); si no, card.
   Este lote añade su propio ticket y fila al índice al final.

Asumido sin preguntar: corregir el nombre del script del punto 1; tocar `scripts/memoria_al_pr.py`,
`Yala/Services/Chat/Guiados/ChatGuidedGroupCreator.swift` y los 28 ficheros de prueba, fuera del `toca:` literal pero
dentro de lo que el encargo manda localizar.
