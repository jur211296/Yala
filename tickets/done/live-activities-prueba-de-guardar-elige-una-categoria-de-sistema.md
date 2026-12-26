---
id: live-activities-prueba-de-guardar-elige-una-categoria-de-sistema
status: done
card: YAL-685
priority: medium
area: "live activities, pruebas"
created: 2026-12-22
updated: 2026-12-25
source: "gate de YAL-658/659/640, medido en la Mini el 2026-12-22"
---

# La prueba de «Guardar» de Apple Pay falla cuando le toca la categoría «Transferencia entre cuentas»

`LiveActivities24UITests.test_applePay_saveFromTheCard_takesTheExpenseOutOfTheInbox` cayó 1 de 3 veces en la misma
corrida. La app hace lo correcto: el fallo es del gancho que prepara la prueba.

- **Medido:** en la vuelta roja el borrador salió con «Transferencia entre cuentas» y la consola dijo
  `LiveActivities24ApplePay: Error al guardar: transferCounterpartyMissing`. Yala no guarda de un toque una
  transferencia sin su otra cuenta, así que el gasto se quedó en la Bandeja.
- **Causa (leída):** `LiveActivities24PruebaUI.applePay` toma `subcategorias.first(where: { $0.category?.isIncome == false })`
  de un `fetch` sin orden, y a veces la primera es una categoría de sistema.

**Arreglo:** en ese `first(where:)`, exigir también `!$0.isAnySystem`. Es una línea de `Yala/`, solo en DEBUG. No se hizo
en el encargo que lo encontró porque quedaba fuera de su `toca:`.

**Mientras tanto:** en `qa/cuarentena.json` desde el 2026-12-22, dueño frank, vence el 2027-01-05. Al arreglarlo, sacarla
de la lista y correr la prueba varias veces: con el fallo dentro pasa la mayoría.

## Cerrado el 2026-12-25 (lote nocturno, YAL-781)

El gancho exige `!$0.isAnySystem` y la prueba salió de `qa/cuarentena.json`. Detalle en
`tickets/done/2026-12-25-lote-nocturno.md`.
