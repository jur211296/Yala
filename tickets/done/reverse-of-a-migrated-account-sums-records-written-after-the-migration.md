---
id: reverse-of-a-migrated-account-sums-records-written-after-the-migration
status: done
priority: low
area: "modo-nube, migración"
created: 2026-10-15
source: "hallazgo de `reverse-to-icloud-merges-prior-icloud-data-without-asking` (2026-10-15). INFERIDO: medir antes de trabajarlo"
updated: 2026-12-16
---

# La vuelta a iCloud de una cuenta migrada suma lo que otro dispositivo escribió en ese iCloud después de migrar

## Lo que se infiere

Desde `reverse-to-icloud-merges-prior-icloud-data-without-asking`, solo la vuelta de un teléfono NACIDO en la nube pregunta
a iCloud qué sumaría. Una cuenta migrada no pregunta, a propósito: su zona es su propio corpus y la vuelta está construida
sobre él (el mapa de coordenadas, la reconciliación).

Pero si otro dispositivo con el mismo Apple ID siguió en modo privado y escribió en esa zona después de la migración, esos
registros no son del corpus de la cuenta y el espejo los suma igual al volver, sin aviso.

## Medir primero

1. ¿Puede otro dispositivo seguir escribiendo en modo privado en esa zona tras la migración? El marcador de la migración le
   llega por el espejo y lo encamina al adopt; falta medir qué pasa si no lo procesa.
2. Si puede, ¿cuántos registros ajenos ve la pregunta de la vuelta (`ICloudPersonalCorpusProbe.foreignCorpusForReverse`)
   en una cuenta migrada? Con un metadato local del espejo por cada fila migrada, lo ajeno debería ser solo eso.

## Y la misma familia en un teléfono nacido en la nube

La pregunta se hace al tocar «Volver a iCloud». Si la vuelta se para antes de montar el espejo (las fases previas tienen
techo de 72 h) y se retoma días después, no se vuelve a preguntar, y lo que otro dispositivo escribiera en ese tiempo se
suma sin aviso. Volver a preguntar al entrar en la fase de montaje lo cerraría.

## Cómo se sabe que está bien

La vuelta de una cuenta migrada no suma sin avisar registros que no eran de su corpus.

## Medido en el lote L21 (2026-12-14) · card YAL-26 — espera decisión de producto

**Reproducido, sin cambio de producto.**

1. *¿Puede otro dispositivo seguir escribiendo en modo privado en esa zona tras la migración?* **Sí** (medido en código): el
   marcador que le llega solo enciende la oferta de entrar a la nube en Almacenamiento (`markerDecision() ==
   .secondaryDeviceCloudLogin`, `StorageSettingsView`); nada le impide seguir apuntando en su iCloud.
2. *¿Lo ve la vuelta de una cuenta migrada?* **No pregunta**: `ReverseICloudPriorDataLogic.asksICloud(isBornCloud: false)`
   es `false`, así que la vuelta sigue sin preguntar y el espejo suma lo que haya
   (`VueltaAICloudCasosMedidosTests.cuentaMigrada_noPregunta`). La sonda sí distinguiría esos registros: cuenta solo lo que no
   tiene metadatos locales del espejo, y las filas migradas los tienen.

**Decisión pendiente (artifact del lote, opción recomendada marcada):** preguntar también a una cuenta migrada cuando la
sonda encuentre registros sin metadatos locales, con un texto propio («otro dispositivo con tu Apple ID escribió…»), y
volver a preguntar al entrar en la fase de montaje si la vuelta se retomó días después. «Empezar sin ellos» ahí borraría
datos de otro dispositivo, y por eso no se toma sin Jürgen.

## Hecho el 2026-12-16 (encargo bugs-cierre-privado-y-vuelta-icloud-migrada, opción A de Jürgen del 14-dic)

- La vuelta de una cuenta migrada **pregunta solo si iCloud tiene registros que este teléfono no conoce**, con texto
  propio («Otro dispositivo escribió en tu iCloud», tabla `VueltaCuentaMigrada.strings` en 16 idiomas). Sin registros
  ajenos, empieza como antes.
- **Vuelve a preguntar justo antes de montar el espejo** si la respuesta tiene más de 24 h o si lo ajeno creció; la nota
  «No estaba cuando elegiste volver. Tu vuelta espera a que decidas.» lo explica. Mientras espera, la vuelta no monta.
- «Empezar sin ellos» sigue siendo una elección explícita con su advertencia; nada se borra sin tocarla.
- Pruebas: `VueltaCuentaMigradaTests` (nueva), `ReverseICloudPriorDataTests`, `VueltaAICloudCasosMedidosTests.cuentaMigrada_pregunta`
  (antes `cuentaMigrada_noPregunta`). 60 casos en 8 suites, verdes.
- Capturas es-419 y en, claro y oscuro: `/Users/jur/Claude/entregas/Yala--bugs-cierre-privado-y-vuelta-icloud-migrada/evidencia/`.
- Device-QA pendiente (no bloquea): con dos iPhone con el mismo Apple ID, migrar en uno, escribir en el otro y volver a
  iCloud en el primero; debe salir la pregunta nueva.
