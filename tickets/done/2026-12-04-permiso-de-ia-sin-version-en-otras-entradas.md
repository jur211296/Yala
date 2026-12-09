---
id: 2026-12-04-permiso-de-ia-sin-version-en-otras-entradas
status: done
priority: medium
area: "ia, privacidad"
created: 2026-12-04
updated: 2026-12-05
source: "revisión de escapes de diciembre 2026 (docs/verificacion/escapes/2026-12.md, candidato C)"
---

# Varias entradas de la IA miran si el permiso se aceptó alguna vez, no si se aceptó su versión vigente

Card del tablero (tablero-varias-entradas-de-la-ia-miran-si-el-per-bvxg): «Varias entradas de la IA miran si el permiso se aceptó alguna vez, no si se aceptó su versión
vigente».

## Qué pasa

El 22-nov un PR versionó el permiso de «Procesamiento de voz e imágenes» (`hasCurrentAIDataConsent`,
`AIConsentRevision.hasCurrentProcessingConsent`). No tocó el atajo de gasto rápido de Siri, que siguió mandando el
texto a la IA a quien había aceptado la versión anterior. Lo arregló el lote E de hallazgos de 2.3.1 el 3-dic, y
`AtajoPermisoIAVersionTests` vigila solo ese atajo.

Medido el 4-dic sobre `origin/2.3.1`: quedan 23 lecturas de `aiDataConsentAccepted` en `Yala/` que no pasan por la
comprobación de versión, en vistas de Grupos, la Bandeja, el Panel y Registros. **No se comprobó** si alguna manda
datos a la IA: puede que solo decidan si enseñar un aviso.

## Qué hacer

1. Triar las 23: cuáles mandan datos a la IA y cuáles solo deciden qué se enseña.
2. Las que mandan datos pasan a `hasCurrentAIDataConsent`.
3. Ampliar `AtajoPermisoIAVersionTests` a un escaneo de todo `Yala/`, con lista de excepciones para las que solo
   enseñan.


## Hecho (lote nocturno A, 5-dic)

Medido sobre `origin/2.3.1` (db7f9014c), sin comentarios: 46 lecturas de `aiDataConsentAccepted` en 18 ficheros. Pasan 22; quedan 24.

**Pasan a la versión vigente** (`hasCurrentAIDataConsent` / `AIConsentRevision.hasCurrentProcessingConsent`), porque
deciden si algo sale hacia la IA:

| Entrada | Qué manda |
|---|---|
| `AppBootstrapper` — acciones rápidas de voz e imagen, recibo soltado, imagen compartida (4) | voz, foto |
| `PanelSheetsModifier` — aviso de permiso y entrada tras desbloquear Pro (2) | voz, foto |
| `PanelView` — «Prueba la voz / la foto» (2) | voz, foto |
| `FABStackView` — Voz e Imagen del «+» (2) | voz, foto |
| `RecordTutorialView` — Primeros pasos, paso de registrar (3) | voz, foto |
| `DetailContainerView`, `RecordsStandaloneView` — entrada tras desbloquear Pro (1 + 1) | voz, foto |
| `ChatSheetView` — permiso que recibe el chat de Yala IA (1) | texto, foto |
| `DividirBoletaDictation`, `DividirBoletaFlowView` — dictado y lectura de la boleta (1 + 1) | voz, foto |
| `GroupVoiceCaptureView`, `GroupPhotoCaptureView`, `GroupAIChatView` — captura de Grupos (1 + 1 + 2) | voz, foto, texto |

**Se quedan** (excepciones de `AtajoPermisoIAVersionTests.soloEnsenanOGuardan`, que solo puede bajar):

| Fichero | Veces | Por qué |
|---|---|---|
| `AppPreferences` | 12 | La preferencia misma: la guarda, la recarga, la apaga y define la comprobación con versión |
| `ViewModifiers` | 3 | La alerta «Yala lo apunta por ti»: escribe la aceptación junto con la versión vigente |
| `AIPrivacySettingsView` | 6 | El interruptor de Ajustes: enseña si se aceptó alguna vez y lo retira |
| `AppBootstrapper` | 1 | La semilla de XCUITest `-uitest-ai-consent`: escribe aceptado y versión |
| `CuentaSolaReglasHoja` | 1 | Decide si vuelve a preguntar a quien aceptó una versión vieja (lee aceptado, versión y última pregunta); además, fuera del `toca:` |
| `DataWipeService` | 1 | El borrado de datos retira la clave |

**La alerta «Yala lo apunta por ti»** funciona igual donde ahora se pide: `AIConsentAlertModifier` escribe aceptado y
`aiDataConsentVersion = AIConsentRevision.processing`, y `AppPreferences` recarga la versión al cambiar `UserDefaults`,
así que tras aceptar la entrada sigue en el acto. Quien aceptó una versión vieja ve ahora la alerta antes de mandar nada,
en vez de mandar sin verla.

Prueba: `AtajoPermisoIAVersionTests.ningunaEntradaDeLaIALeeElPermisoSinSuVersion` recorre `Yala/**/*.swift` y falla si
aparece un fichero nuevo que lee el «aceptado» suelto, si un recuento sube o baja sin bajar su excepción, o si una
excepción ya no se usa. No se tocó el texto del permiso ni `AIConsentRevision.processing`.
