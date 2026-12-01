Yala
# Arreglar cuatro bugs de Primeros pasos que salieron del QA guiado de la 2.3 build 13
---
toca: Yala/App/Views/Onboarding/PrimerosPasos/,Yala/App/Logic/TutorialPermissionMoments.swift,Yala/App/Models/SetupChecklistManager.swift,Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaView.swift,Yala/App/Views/Chat/Guiados/ChatGuidedCreateFlowCard.swift,Yala/App/Views/Chat/Guiados/ChatGuidedFlowCard.swift,YalaTests/PrimerosPasosQAGuiado23/,YalaUITests/PrimerosPasosQAGuiado23/,tickets/backlog/2026-11-30-primeros-pasos-bugs-qa-guiado-2-3.md,tickets/done/2026-11-30-primeros-pasos-bugs-qa-guiado-2-3.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/qa-guiado-2-3-build-13
---

Pedido de Jürgen (30-nov, noche): resolver antes de la subida a producción de mañana los bugs pequeños de onboarding que salieron del QA guiado de la build 13 (los había dejado en 2.4 alta; pasan a 2.3). Sesión de la noche en la Mini; mañana Jürgen prueba la build 14.

## Contexto
Cada card trae el detalle y la medición en el tablero (`tablero ver <id>`; búscalas por título). Son cuatro:
1. «Bug: en la práctica de Primeros pasos, la foto no ofrece «Usar el recibo de ejemplo»»: sin el botón, una persona nueva tiene que buscar una foto propia. Sospecha: `RecordTutorialView` carga `exampleImages` en otro @State que la hoja lee dentro de su cierre (la trampa de `.claude/rules/swiftui-ds.md`). Reprodúcelo con un XCUITest con `-test-iterations 3` antes de arreglar.
2. «Bug: el texto de la «Prueba de cortesía» sale cortado en el iPhone 14»: se pinta en dos sitios (aviso de `RecordTutorialView` y `CourtesyTrialStrip`). Reproduce a 390 pt con texto normal y arregla ambos si comparten patrón.
3. «Bug: con las notificaciones de Yala apagadas, pedir un aviso de presupuesto no dice nada»: con el permiso denegado debe salir la misma alerta que ya usan los pagos planificados (lleva a Ajustes), en los 5 llamadores de `TutorialPermissionMoments.remindMeChosen()`. Prueba de la lógica (denegado → alerta) y pin de cableado de los 5.
4. «Primeros pasos vuelve a empezar al volver a entrar a una cuenta de la nube que ya los había completado»: el progreso está solo en UserDefaults. Recomendación de Frank, que Jürgen no contradijo: no mostrar Primeros pasos a quien vuelve a una cuenta que ya los completó. Hazlo en dos capas: (B) ocultarlos siempre que la cuenta de la nube ya tenga datos, aunque no conste «completado»; y (A) guardar «completado» en la cuenta, solo si cabe sin tabla ni migración nueva en Supabase/CloudKit ni cambio de gateway. Si A necesita eso, deja solo B, anota A en la card para 2.4 y dilo en el cierre. Prueba que cierre sesión y vuelva a entrar.

## Qué se pide
1. `git fetch` y trabaja sobre `origin/2.3`. Orden: 1, 2, 3, 4.
2. Mueve cada card a done con evidencia, o a «in qa» asignada a Jürgen con guion corto si pide un iPhone real (el 4 sí: dos inicios de sesión en iPhone).
3. Cambia a versión 2.3 las cards de este lote si siguen en 2.4.
- Prueba sola al máximo, con simulador, pruebas y capturas, con el criterio de `/barrido-qa`. Solo pasa a «in qa» asignada a Jürgen la parte que sí o sí pide un iPhone real, con un guion corto; lo demás pasa a done con evidencia. Jürgen prueba la build 14 mañana.
- Puedes usar el iPhone 14 real por DeviceMCP. En la Max puedes usar un segundo simulador además del de otra sesión; en la Mini, uno solo.
- Pipeline serial: limpiar, compilar con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar, apagarlo. Al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; no toques las de un worktree vivo.
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final. Ninguna espera de más de 3 min sin escribir avance.
- Los tests nuevos van en la subcarpeta propia de `toca:`. Todo ticket nuevo tiene card: crea o enlaza la card de cada ticket nuevo.
- Si necesitas un archivo fuera de `toca:`, mira con `mirar` y `gh pr list` que nadie más lo toque; si no choca y el cambio es menor, hazlo y anótalo en «Decidido sin consultar».
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de producción ni de App Store Connect. No subas builds. Sin firma de IA en commits ni en el PR.
- Sin tablas ni migraciones nuevas en Supabase o CloudKit, ni cambios del gateway.

## Cómo se sabe que está bien
- Los cuatro casos tienen su prueba (lógica o XCUITest) en verde y captura de antes y después donde se vea (`capturas/antes.png`, `capturas/despues.png` en el worktree, rutas listadas en el cierre).
- Un PR contra 2.3 en auto-merge. Espera como máximo ~5 min por si choca con otro PR y cierra sin esperar el CI.
- Si el trabajo queda completo, termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.
- Si hay una decisión vital que no puedes resolver: es nocturno, así que checkpoint recuperable sin completar lo incompleto y card «Espera decisión» para Jürgen.

## Paso 0 — decisiones

> Resueltas por la sesión (semi): ninguna es vital ni irreversible. Se discuten en el PR.

**D1 · Bug 1, cómo llega el recibo de ejemplo a la hoja de la foto** → la hoja carga las imágenes ella misma
(`RecordTutorialView.loadExampleImages()` dentro del cierre del `.sheet`) y se retira el `@State exampleImages`.
Por qué: es el molde de `swiftui-ds.md` y quita el estado que la hoja leía viejo; `UIImage(named:)` cachea. Alternativa
descartada: `.sheet(item:)`, que obliga a un tipo `Identifiable` nuevo para un dato que no cambia.

**D2 · Bug 2, dónde está el corte** → se mide primero a 390 pt (simulador iPhone 14, iOS 27.2) en la tarjeta de entre
maneras y en la franja `CourtesyTrialStrip` de voz, foto y Yala IA; se arregla lo que se vea cortado con el mismo patrón
en los dos sitios. Por qué: la card no dice en cuál lo vio Jürgen.

**D3 · Bug 3, cuántos llamadores** → seis, no cinco: el paso 1 (`FirstAccountFlowView`, recordatorio de la tarjeta)
tiene el mismo patrón y cae en `toca:`. La regla pasa a `afterYesRemindMe(.denied) → .settingsAlert`, y el «saltar en
XCUITest» se mueve dentro de `remindMeChosen()` (antes, copiado en cada llamador) con un seam
`-uitest-notifications-denied` para poder probar la alerta. Cada llamador presenta la alerta con el
`tutorialNotificationRetry` que ya usan los pagos. El flujo sigue avanzando: la alerta solo informa y lleva a Ajustes.
Fuera de `toca:` se toca una línea de `YalaTests/Bienvenida23BaseTests.swift` (afirmaba el comportamiento viejo) y
`UITestHooks.swift` (el seam).

**D4 · Bug 4, capa A (guardar «completado» en la cuenta)** → no va en esta tanda; solo la capa B. Medido: el servidor
no filtra claves de `user_preferences`, así que A no pide tabla ni gateway. Pero exige una clave nueva en la taxonomía
de sincronización (`PrefSyncKey`, fuera de `toca:`, con sus pruebas de paridad y su aplicación al bajar), y en modo
iCloud la clave viajaría por el iCloud KV del Apple ID, no por la cuenta de Yala: el mismo agujero que sacó el
consentimiento de Grupos de ese enum. No es un cambio menor la noche antes de subir. Queda en la card para 2.4.

**D5 · Bug 4, capa B (ocultar a quien vuelve)** → la entrada de vuelta (`AppEntryKind.reentry`: adoptar una cuenta de la
nube que ya existe o restaurar de iCloud) marca «vuelve a una cuenta con datos» y el mazo no se muestra; un alta nueva
(`.freshInstall`, y `markAsNewInstall`) la retira. La marca no se borra con el vaciado del cierre de sesión, porque la
adopción puede vaciar después de marcarla. Por qué: «entra a una cuenta que ya existe» es exactamente la señal de que la
cuenta tiene datos, y ya la decide `EntryOnboardingEffects`. La prueba con dos inicios de sesión reales va al iPhone de
Jürgen (el simulador no tiene sesión de nube).

**D6 · Simulador** → uno propio de 390 pt (iPhone 14, iOS 27.2) creado por la sesión y borrado al cerrar; el gate corre
en el `iPhone 17 Pro` de siempre, en cola.
