# Estabilizar dos pruebas de interfaz, traducir los gastos de ejemplo de la IA y cerrar los tickets de QA que ya pasaron
---
toca: YalaUITests/CompartidoInvitarYEntrada/,YalaUITests/CompartidoSeccionPersonas/,Yala/App/Views/Chat/,Yala/App/Views/Onboarding/WelcomeShowcaseDemoView.swift,Yala/Utils/L10n+UXAudit22Lote18Decididas.swift,Yala/Resources/de.lproj/Localizable.strings,Yala/Resources/en-GB.lproj/Localizable.strings,Yala/Resources/en.lproj/Localizable.strings,Yala/Resources/es-419.lproj/Localizable.strings,Yala/Resources/es-AR.lproj/Localizable.strings,Yala/Resources/es-ES.lproj/Localizable.strings,Yala/Resources/es.lproj/Localizable.strings,Yala/Resources/fr.lproj/Localizable.strings,Yala/Resources/it.lproj/Localizable.strings,Yala/Resources/ja.lproj/Localizable.strings,Yala/Resources/nl.lproj/Localizable.strings,Yala/Resources/pl.lproj/Localizable.strings,Yala/Resources/pt-BR.lproj/Localizable.strings,Yala/Resources/pt.lproj/Localizable.strings,Yala/Resources/zh-Hans.lproj/Localizable.strings,YalaTests/GastosEjemploIAIdioma/,tickets/qa/,tickets/done/
esfuerzo: medium
cierre: cierra-sola
depende: Yala/arreglo-cierre-migracion-flujo-de-caja-y-pulido-build-14
---

Pedido de Jürgen (1-dic, 6:08): hacer los hallazgos de cierres que recomendó Frank. Este lote junta tres cards chicas. Base `2.3`.

## Contexto
- Dos pruebas de interfaz fallan cuando corren en tanda y pasan solas: «Nuevo registro desde Compartido» y «Añadir persona» (carpetas `CompartidoInvitarYEntrada` y `CompartidoSeccionPersonas`). Card: «Pruebas de interfaz que fallan en tanda y pasan solas…».
- Los dos gastos de ejemplo que apunta Yala IA salen siempre en español, también con la app en inglés u otro idioma (visto al grabar el vídeo de vista previa 2.3). Card: «Los gastos de ejemplo que apunta la IA salen en español en la app en todos los idiomas». La sesión de marketing en la Max corrige a la vez los textos de pt-PT: no toques `pt-PT.lproj`; si el ejemplo en pt-PT falta, anótalo en el cierre.
- `tickets/qa/` tiene unos 20 tickets que ya pasaron en los barridos de QA y siguen ahí. Card: «Cerrar los ~20 tickets de la carpeta de QA que ya pasaron en los barridos».

## Qué se pide
1. Pruebas en tanda: encuentra la causa real (estado compartido entre pruebas, espera, datos que se arrastran) y arréglala en las pruebas o en el código si es un bug real. Las dos deben pasar en tanda tres corridas seguidas en el simulador.
2. Gastos de ejemplo: que salgan en el idioma de la app para todos los idiomas con localización (menos pt-PT), con prueba que lo fije. No cambies cómo se guarda ni se categoriza el gasto.
3. Tickets de QA: para cada ticket de `tickets/qa/` revisa su evidencia (cierres, PR, capturas, tests); los que pasaron de verdad van a `tickets/done/` con su card en done; los que no, se quedan con una línea que diga qué falta. No cierres nada sin evidencia.
4. Cada card en done con evidencia. Enlaza o crea la card de todo ticket nuevo.
5. Pruébate solo al máximo con simulador (uno solo en la Mini), tests y capturas, criterio de /barrido-qa. Si algo se ve, `capturas/antes.png` y `capturas/despues.png` listadas en el cierre.
6. Informe de cierre como artifact visual de Claude.

## Qué NO hay que tocar
- Nada fuera de `toca:`. No toques `pt-PT.lproj`. No toques los `.ckdb` sin commitear. Sin firma de IA.

## Cómo se sabe que está bien
- Las pruebas pasan en tanda; los ejemplos salen traducidos con test; los tickets de QA con evidencia están en done. PR contra `2.3` en auto-merge; espera como máximo ~5 min por si choca.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar». Español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones (resueltas en semi; la de `DevSeedDrafts` la contestó Jürgen)

1. **Dónde nacen los gastos de ejemplo.** No en el chat: son los dos borradores de la semilla, `DevSeedDrafts.draftNoteA/B`
   («Almuerzo equipo», «Taxi aeropuerto»), fuera del `toca:`. Jürgen (1-dic): opción A, tocar solo esas dos líneas.
2. **Textos.** Claves nuevas `devseed.drafts.teamLunch` / `airportTaxi` en los 15 `Localizable.strings` del `toca:`; en los
   cuatro españoles el texto no cambia (las pruebas de interfaz corren fijas en `(es)` y buscan la fila por él). pt-PT no se
   toca: hereda el de `pt` por la búsqueda variante → padre. Accesores en `L10n+UXAudit22Lote18Decididas.swift` (el único
   fichero L10n del `toca:`), con su `l18` que ya hace esa búsqueda.
3. **Prueba.** `YalaTests/GastosEjemploIAIdioma/`: cada idioma tiene las dos claves y fuera del español no son las del español;
   la semilla sigue `LanguageManager`; pt-PT no cae al español.
4. **Pruebas en tanda.** Las dos que fallan son `CompartidoInvitarYEntradaUITests.test_anadirPersona…` y
   `CompartidoGratisSinProUITests.test_nuevoRegistro_botonCompartido…` (PR de activar la parte personal, 1-dic): las dos caen
   en `waitForSettledLayout` tras escribir. Se reproduce en tanda antes de arreglar; el arreglo va en la prueba, no en el
   ayudante compartido de `Support/`, salvo que la causa esté ahí (entonces se pregunta).
5. **Tickets de QA.** Solo pasan a `done` los que tienen evidencia citable (PR mergeado + prueba o captura o veredicto). Los
   demás se quedan con una línea «Falta: …».
