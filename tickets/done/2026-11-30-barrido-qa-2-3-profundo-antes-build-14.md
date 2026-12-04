---
id: 2026-11-30-barrido-qa-2-3-profundo-antes-build-14
status: done
priority: high
area: "qa, primeros-pasos, dividir-boleta, compartido, activacion, cursor-del-monto, logo-propio, bienvenida"
created: 2026-11-30
updated: 2026-12-01
source: "encargo 2026-12-01-barrido-qa-profundo-2-3-antes-build-14"
---

# Barrido profundo de la 2.3 antes de la build 14

Último barrido antes de producción. Sobre una integración local de `origin/2.3` con los cuatro PR de la noche
(Primeros pasos, Dividir una boleta, activar la parte personal, cursor del monto y logo propio), que se mezclan sin
conflicto. Detalle: `docs/qa/barrido-2-3-profundo-antes-build-14/lista.md`; lo que queda para Jürgen: `tanda.md`.

- **Interfaz, simulador:** 29/29 de lo nuevo de la noche y 28/28 de los flujos críticos (32 min).
- **iPhone 14 con Yala Dev de la integración:** usuario que vuelve con iCloud real, registrar a mano, Primeros pasos
  (franja de la voz, recibo de ejemplo, aviso con notificaciones negadas), primer presupuesto, Compartido gratis sin
  grupos, cerrar sesión y volver a entrar. Los cuatro bugs del QA guiado de la build 13 que se ven en el teléfono, arreglados.
- **Cards nuevas (2.3, baja):** «Guardar S/ 1049.50» sin coma de miles; «Supermerca-dos» con guion en el selector de
  categoría; el nombre que se vuelve a pedir al traer datos con el perfil a medias.
- **Cards cerradas:** correo automático de la bienvenida y repartir un recibo con IA.

## Pruebas en rojo

### Unitaria entera (`YalaTests`, scheme Yala Dev, iPhone 17 Pro, integración)

17.255 casos en 2.136 suites; **19 casos en rojo, todos del entorno y ninguno de la app**. Son escaneos del código
fuente que calculan la raíz del repo desde `#filePath`: la integración vivía en `/private/tmp/…` y el compilador la vio
como `/tmp/…`, así que las rutas salen con un prefijo de más (`…/scratchpad/int/pad/int/Yala/…` o
`/privateYala/App/…`) y el escaneo no encuentra ficheros o no casa sus nombres. Ejemplo medido: `noOtherCaller()`
encuentra los seis mismos llamadores que espera, solo que con `/private` delante. Los 19 pasan en la corrida completa de
CI sobre `2.3` tras el pulido. Log: `unit.log` de la sesión (scratchpad). No son inestables: no se reintentaron.

- AppleIDCloseNoticeTests.swift · "MUTACIÓN: el aviso ya no es un `.alert`, y su título y su botón destructivo viven en UNA vista"
- AttestSessionTokenLogicTests.swift · everyAttestRequired401_reportsTheSentToken()
- ContentViewReadinessReleaseWiringTests.swift · markReady_livesOnlyInTheImmediateApply()
- FluidezHapticosWiringTests.swift · everyReorderableList_vibratesOnDrop()
- FluidezHapticosWiringTests.swift · noRawFeedbackGenerators_outsideDSHaptic()
- GroupICloudIdentitySeedTests.swift · "El seed de identidad del boot no depende del fetch que la Fase 3 borra"
- GroupsOnlySignUpPreferenceResetTests.swift · "censo: dos llamadores de producción, ninguno en Restaurar ni en el alta personal"
- ModelConfigurationCloudKitWiringTests.swift · everyTestConfiguration_declaresCloudKitDatabase()
- ModelConfigurationCloudKitWiringTests.swift · noTestConfiguration_optsIntoAutomatic()
- PrimerosPasosQAGuiado23Tests.swift · noOtherCaller()
- PrivateExitInboundCaptureTests.swift · "nadie fuera de InboundCaptureDrain drena las colas de Apple Pay, Siri y avisos del banco"
- RegistrosEstadisticasIgualesTests.swift · "Nadie más que la pieza compartida monta RecordsTabView"
- RepeatForeverConVisibilidadTests.swift · cadaRepeatForeverVaDetrasDeSuEstado()
- RepeatForeverConVisibilidadTests.swift · elPulsoDeLaTendenciaNoEsSinFin()
- RepeatForeverConVisibilidadTests.swift · lasExcepcionesSiguenTeniendoRepeatForever()
- RepeatForeverConVisibilidadTests.swift · todoRepeatForeverTieneCondicionDeVisibilidad()
- SheetGlassBackgroundWiringTests.swift · noView_paintsAPresentationBackground()
- SheetGlassBackgroundWiringTests.swift · noView_usesGlassSheet()
- ShortDatesFollowTheLocaleOrderTests.swift · noFixedDayMonthOrderLeft()

### Interfaz

Local: 0 rojos en 57 casos. Ninguna prueba falló por timeout.

### CI de los PR de la noche

Primeros pasos, Dividir una boleta y activar la parte personal tienen la unitaria en rojo en su CI por dos casos que
dependen del día y caen el 1 de diciembre en cualquier rama: `CashFlowProjectionCalculatorTests.currentMonth_hasProgress()`
y `HeroPorTramosTests.porTramos_daLasMismasCifrasQueDeUnaVez(slice:)`. Los arregla el PR del cursor del monto (fija su
«ahora»); en la integración los dos pasan.
