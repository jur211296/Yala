---
id: 2026-12-04-bandeja-aviso-permiso-de-ia
status: done
priority: medium
area: inbox
created: 2026-12-04
updated: 2026-12-05
card: tablero-bandeja-aviso-para-aceptar-el-permiso-de-121f
source: decisión de Jürgen del 4-dic-2026 (opción A, sin maqueta previa)
---

# Bandeja: aviso para aceptar el permiso de IA

## Qué pasaba

Con la capa de IA liviana encendida y sin el permiso de IA vigente, los cargos que llegan a la Bandeja se quedan con la
lectura local (`BandejaIAServicio.lanzar`) y nada lo decía.

## Qué se hizo (2026-12-05, lote nocturno D)

- Aviso discreto arriba de la Bandeja (`BandejaIAAvisoView`), en Pendientes y fuera de la selección: «La IA puede ordenar
  estos cargos por ti», con «Activar la IA», que abre el permiso de siempre (`.aiConsentAlert`, texto
  `AIConsentRevision.processing`), y una X.
- Solo sale con `BandejaIAInterruptor.encendida` y sin `AIConsentRevision.hasCurrentProcessingConsent()`.
- La X lo cierra y vuelve a los 30 días (`BandejaIAAvisoLogic`, fecha en `UserDefaults` con clave propia
  `bandejaIAAviso.dismissedAt`, de este teléfono). Al aceptar el permiso se va, y los cargos nuevos pasan por la IA
  porque la capa mira el permiso vigente en cada tanda.
- Textos en 16 idiomas (`BandejaIAAviso.strings`). Pruebas: `YalaTests/BandejaIAAviso/` y
  `YalaUITests/BandejaIAAviso/` (sale sin permiso, se cierra y no vuelve al relanzar, «Activar» abre el permiso, no sale
  con el permiso). Capturas de antes y después en claro y oscuro.
- Fuera: la clave del cierre no está en la lista del borrado de datos (`DataWipeService`, fuera del encargo): tras
  «Vaciar datos» un aviso cerrado sigue cerrado hasta sus 30 días.
