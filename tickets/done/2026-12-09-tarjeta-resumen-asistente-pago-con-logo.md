---
id: 2026-12-09-tarjeta-resumen-asistente-pago-con-logo
status: done
priority: medium
area: "planificacion, pagos-planificados, asistente"
created: 2026-12-09
updated: 2026-12-09
card: tablero-en-el-asistente-de-pago-planificado-la-t-ax6l
source: "Encargo «Asistente de pago planificado: la tarjeta del resumen muestra el logo que elegiste (opción B)». Decisión de Jürgen del 2026-12-09 (t2326u): «3. B creo», sobre lo que dejó abierto el PR de arreglos chicos 2.4."
---

# Asistente de pago planificado · la tarjeta del resumen muestra el logo

## Qué cambia para la persona

En el último paso del asistente («¿Lo creamos así?»), la tarjeta de arriba pinta el logo que se va a guardar: el que
elegiste, el automático que propone el nombre o tu foto. Con «Ninguno», o sin logo posible, sigue el icono de la
categoría. Al cambiar el logo en la hoja, la tarjeta cambia al volver.

## Dónde

- Regla del logo: `MerchantLogoRowValue.logo` (`MerchantLogoPicker.swift`), junto a la que da el texto de la fila «Logo».
- Tarjeta: `FirstPaymentCardPreview` (parámetro opcional `logo`, por defecto `nil`) y `FirstPaymentRowPreview`
  (`PlanningIntroPages.swift`, mismo parámetro; fuera del `toca:` inicial, aprobado por Jürgen).
- Asistente: `AsistentePagoPlanificadoView.resumen` pasa `estado.extras.brandLogoID` y `customLogoData`.
- Primeros pasos y la tarjeta de los flujos guiados no pasan el parámetro: se ven igual.

## Pruebas

- `YalaTests/LogoTarjetaResumenAsistente/`
- `YalaUITests/LogoTarjetaResumenAsistente/`
