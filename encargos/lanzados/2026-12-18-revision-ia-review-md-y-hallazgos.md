Yala
# Revisión de código con IA: crear REVIEW.md, ampliar casos y arreglar los 2 hallazgos reales
---
toca: REVIEW.md, .claude/code-review/eval/cases.yaml, .claude/code-review/eval/config.yaml, Yala/App/ViewModels/RecordsViewModel.swift, Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift, YalaTests/RevisionIAHallazgos/, tickets/done/2026-12-18-revision-ia-review-md-y-hallazgos.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-607
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 16:40 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Seguimiento de la prueba mínima de revisión de código con IA (YAL-519, PR #1559). Autorizado por Jürgen el 18-dic en el chat de Frank para que Frank decida sobre los 5 comentarios y siga lanzando lo recomendado sin gasto extra (decisión `t2471u`, recibo `01MA5HE1P7B5935ARZQMJPDP22`).

Card en Linear (Media, v2.4): **YAL-607** — Revisión de código con IA: crear REVIEW.md, ampliar casos y arreglar los 2 hallazgos reales. https://linear.app/yala-pe/issue/YAL-607/revision-de-codigo-con-ia-crear-reviewmd-ampliar-casos-y-arreglar-los

## Contexto
La prueba mínima de `/eval-builder` (PR #1559, `tickets/done/2026-12-17-eval-builder-prueba-minima-max.md`) dio 2 de 3 errores conocidos encontrados (se le escapó PR 1431 sobre línea de tarjeta en cuotas) y 5 comentarios importantes en los 2 PRs sanos (908 y 938).
Tras revisar el código real en `origin/2.4`, se clasificaron los 5 comentarios así:
- **Reales (2):**
  1. PR 908: `RecordsViewModel.allRecordsSelected` compara solo `selectedRecordIDs.count >= total`; con un filtro activo puede marcar «Deseleccionar todo» cuando ninguno de los registros visibles está seleccionado.
  2. PR 938: `FirstAccountFlowView.advance()` no tiene guarda explícita contra doble toque/reentrada al pasar a `.done` y llamar a `createAccount()`.
- **Ruido / no valen la pena como «importante» (3):** hoja de borrar de prueba vacía (defensivo si el caller filtra), tema de pregunta a chat en prueba de cortesía, y ocultar secciones del Panel al terminar paso 2 (decisión de producto).

## Qué se pide
1. **Crear `REVIEW.md` en la raíz del repo:**
   - Claro, breve y específico para Yala, incorporando las dos reglas derivadas de YAL-519:
     - **Totales y campos compartidos:** si un PR cambia qué entra en un total, mueve un monto de un campo a otro o cambia una fórmula (saldo, presupuesto, línea de tarjeta, cuotas, metas, préstamos), revisar a todos los consumidores (iOS, web, gateway/IA, MCP) y señalar cuáles quedan desalineados.
     - **Filtro de ruido:** documentación desactualizada, comentarios defensivos ya cubiertos por el llamador, decisiones explícitas de producto/copy o rendimiento sin caso medible son `nit`, nunca `important`.
   - Añadir brevemente los invariantes críticos de Yala que más duelen si se rompen (monedas/céntimos, paridad iOS↔web, RPCs cerradas y permisos de Supabase).
2. **Ampliar `.claude/code-review/eval/cases.yaml` (sin correr una vuelta nueva):**
   - Mantener los 5 casos actuales y agregar entre 8 y 12 casos reales de bugs ya arreglados en el historial de `origin/2.4` (PRs donde un fix posterior arregló un bug real de lógica/sync/web/UI) + 2 o 3 PRs sanos adicionales, verificando que los commits `base` y `head` existen en git y que el YAML es válido.
   - Mantener `config.yaml` limpio con comentario de costo real observado en Yala (~2.38 USD por revisión en plan Team) para presupuestar futuras corridas.
   - **PROHIBIDO correr `claude code-review eval run` en esta sesión** (la corrida se hará solo cuando se decida con el set ya ampliado).
3. **Arreglar los 2 hallazgos reales chicos confirmados:**
   - `RecordsViewModel.allRecordsSelected`: verificar que todos los registros del período filtrado (`groupedRecords`) estén contenidos en `selectedRecordIDs` (en lugar de comparar solo `.count >= total`).
   - `FirstAccountFlowView.advance()`: agregar guarda contra doble toque / reentrada antes de llamar `createAccount()` cuando `next == .done` (p. ej. `guard step != .done, !isCreatingAccount else { return }` con `@State private var isCreatingAccount = false`, reseteándolo si falla o en `createAnother()`).
   - Agregar pruebas unitarias en `YalaTests/RevisionIAHallazgos/` cubriendo ambos arreglos.

## Qué NO hay que tocar
- No correr `claude code-review eval run` ni gastar créditos/API de pago.
- No tocar cuotas, conciliador ni `webapp/`.

## Cómo se sabe que está bien
- `REVIEW.md` existe en la raíz y refleja las reglas de YAL-519.
- `.claude/code-review/eval/cases.yaml` tiene ~15–20 casos totales con SHAs verificados en git y YAML válido.
- Los 2 bugs chicos quedan corregidos y cubiertos con pruebas unitarias en `YalaTests/RevisionIAHallazgos/` en verde.

## Pruebas y dispositivos
- Pipeline serial de Yala: limpiar (simuladores muertos, DerivedData de sesiones cerradas, cachés de XcodeBuildMCP de worktrees que ya no existen) → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, `-derivedDataPath` propio) sin simulador encendido → encender 1 simulador → correr pruebas filtradas con `test-without-building -only-testing:…` → apagarlo. No solapes compilación, simulador y tests. La suite completa, una sola vez antes del PR.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Reglas obligatorias del iPhone 14 de QA: solo `Debug-Dev` y cuenta `test@yala-app.pe`, nada en Compartido ni grupos reales, registros `PRUEBA-…` borrados antes de cerrar, nunca el iPhone 18 Pro Max personal de Jürgen.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR: `Closes YAL-607`.
- Commits y PR sin firma de IA.
- No despliegues nada ni corras nada que gaste dinero.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con `/cerrar-total`.


## Paso 0 — decisiones (resueltas en semi, sin consulta: todas menores y reversibles)

1. **`allRecordsSelected`**: compara pertenencia (cada registro de `groupedRecords` está en la selección), no conteo. Más elegidos que visibles sigue siendo «todo» si están todos los visibles.
2. **Doble toque en la primera cuenta**: la causa medida es que `Logic.next(after: .done)` devuelve `.done`, así que un segundo `advance()` volvía a crear la cuenta. Guarda pura `FirstAccountFlowView.canAdvance(from:isCreatingAccount:)` (testeable) + `@State isCreatingAccount`, que se suelta si falla y en «Crear otra cuenta». No se toca `FirstAccountFlowLogic.swift` (fuera del `toca:`).
3. **PRs 908 y 938 en `cases.yaml`**: dejan de ser «sanos». Los dos hallazgos que se dan por reales los metieron esos PRs (medido en su diff), así que pasan a llevar su hallazgo esperado; si no, la próxima corrida contaría como ruido lo que es un acierto.
4. **Casos nuevos**: base = primer padre del merge, head = el merge (convención de los casos existentes). Se aceptan solo con el arreglo posterior localizado y la línea culpable en `head`.
5. **`config.yaml`**: solo comentario del costo medido (2,38 USD por revisión; corrida del 17-dic), sin cambiar `reps` ni `level`.
6. **Otras instancias del patrón de conteo** (`InboxView` compara `selectedDraftIDs.count == filteredDrafts.count`): fuera del `toca:`, van a «Encontrado» con card, no se arreglan aquí.
