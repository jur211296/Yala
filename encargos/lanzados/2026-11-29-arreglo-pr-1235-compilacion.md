Yala
# Arreglar la compilación del PR de Robustez de avisos y correo al mezclarse con 2.3 (FirstBudgetFlowView y Category)
---
toca: Yala/App/Views/Onboarding/PrimerosPasos/FirstBudgetFlowView.swift,YalaTests/ArregloPR1235Compilacion/,tickets/backlog/2026-11-29-arreglo-pr-1235-compilacion.md,tickets/done/2026-11-29-arreglo-pr-1235-compilacion.md
esfuerzo: medium
cierre: cierra-sola
---

Pedido de Jürgen (29-nov, 16:19 Lima): arreglar el CI antes de la subida a TestFlight. Sesión corta.

## Contexto
- El PR #1235 (https://github.com/jur211296/Yala/pull/1235), «Robustez de avisos y correo», está en auto-merge contra 2.3, pero no mergea: en el run https://github.com/jur211296/Yala/actions/runs/46312975720 el job `tests` falló en «Build for testing» con un error de compilación real: `FirstBudgetFlowView.swift:217`, `ForEach` necesita que `Category` sea `Identifiable` (** TEST BUILD FAILED **). Los tests no llegaron a correr.
- La rama no toca `Category` ni `FirstBudgetFlowView`. El run compila el merge con 2.3, así que lo más probable es un choque con algo que entró en 2.3 después (por ejemplo, el PR #1234 de textos grandes) o que 2.3 misma ya no compila.

## Qué se pide
1. Trabaja sobre la rama `encargo/2026-11-29-robustez-avisos-y-correo` (no abras otro PR). `git fetch`, rebase sobre `origin/2.3` y compila el target de pruebas (`xcodebuild build-for-testing -jobs 2`). Comprueba también si `origin/2.3` sola compila, y anota cuál de los dos es el roto.
2. Arregla la causa con el cambio mínimo. Si 2.3 sola está rota, el arreglo va igual en esta rama y lo dices en el cierre. Si el arreglo necesita un archivo fuera de `toca:`, mira con `mirar` y `gh pr list` que nadie más lo toque y pide permiso con `consulta-bot` (el bot lo resuelve).
3. Corre solo las pruebas de los archivos tocados y de Primeros pasos; nada de la suite entera. Ninguna espera de más de 3 min sin escribir avance. Antes de compilar mira la carga de la máquina. En la Max puedes usar un segundo simulador; en la Mini, uno solo.
4. Push a la misma rama; el PR sigue en auto-merge. Espera como máximo ~5 min por si choca con otro PR y cierra sin esperar el CI.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Nada fuera de `toca:` sin el permiso del paso 2. Nada de producción. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- `build-for-testing` compila en local sobre la rama rebaseada, y el ticket dice la causa y el arreglo.
- Si el trabajo queda completo, termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano.

## Paso 0 (resuelto por Frank, modo nocturno)

- **¿Rebase o merge de 2.3?** Merge. La rama ya traía una mezcla de 2.3 y un rebase la reescribiría entera; el PR
  sigue en auto-merge y GitHub mergea igual.
- **¿Cuál está roto?** Ninguno en local: 2.3 sola y la rama mezclada compilan con Xcode 27.2. El CI usa 27.1, que
  aquí no está.
- **¿Se cambia código sin reproducir?** Sí, una línea en `FirstBudgetFlowView.swift` (`id: \.persistentModelID`
  en el `ForEach`). Mismo comportamiento, y quita la dependencia de la conformidad que el CI no encontró.
- **¿Pruebas de interfaz?** Solo el caso que toca las fichas de categoría, no las 13 clases que el script asocia a
  todo el PR: esas ya las corrió el gate del propio PR.
