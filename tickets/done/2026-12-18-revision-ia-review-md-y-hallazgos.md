---
id: 2026-12-18-revision-ia-review-md-y-hallazgos
status: done
priority: medium
area: "proceso, revisión de código; registros; primeros pasos"
created: 2026-12-18
updated: 2026-12-18
card: YAL-607
source: "encargo 2026-12-18 · seguimiento de la prueba mínima de revisión de código con IA (YAL-519)"
---
# Revisión de código con IA: REVIEW.md, casos ampliados y los 2 hallazgos reales

## Qué cambia para quien usa la app

- **Registros, selección múltiple.** El botón «Seleccionar todo / Deseleccionar todo» mira si están
  marcados todos los registros que se ven, no solo cuántos hay marcados. Antes, con una selección
  hecha bajo otro filtro, podía decir «Deseleccionar todo» sin ningún registro visible marcado.
- **Primeros pasos, primera cuenta.** Un doble toque en el último paso ya no puede crear la cuenta
  dos veces. La causa: desde «¡Lista!» el paso siguiente vuelve a ser «¡Lista!», y un segundo avance
  llamaba otra vez a crear la cuenta.

## Qué se tocó

- `Yala/App/ViewModels/RecordsViewModel.swift`: `allRecordsSelected` compara pertenencia.
- `Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift`: guarda
  `canAdvance(from:isCreatingAccount:)` al entrar en `advance()` y marca `isCreatingAccount`, que se
  suelta si la creación falla y con «Crear otra cuenta».
- `YalaTests/RevisionIAHallazgos/RevisionIAHallazgosTests.swift`: 9 casos (4 de selección, 5 de la
  guarda y su cableado).
- `REVIEW.md` en la raíz: qué es `important`, la regla de totales y campos compartidos, los
  invariantes de Yala y el filtro de ruido.
- `.claude/code-review/eval/cases.yaml`: de 5 a 17 casos (14 con error conocido, 3 sanos). Los PR
  908 y 938 pasan a llevar su hallazgo real. SHAs y líneas comprobados contra git; YAML válido.
- `.claude/code-review/eval/config.yaml`: comentario con el costo medido (2,38 USD por revisión).
  No se corrió ninguna vuelta.

## Lo que quedó fuera

- La Bandeja tiene el mismo patrón de conteo en su «Seleccionar todo»: card YAL-608.
