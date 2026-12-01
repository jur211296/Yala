---
id: 2026-11-30-primeros-pasos-bugs-qa-guiado-2-3
status: done
priority: high
area: "primeros-pasos, notificaciones, voz, foto"
created: 2026-11-30
updated: 2026-11-30
card: tablero-bug-en-la-practica-de-primeros-pasos-la-9q0q, tablero-bug-el-texto-de-la-prueba-de-cortesia-sa-t4en, tablero-bug-con-las-notificaciones-de-yala-apaga-xr5d, tablero-primeros-pasos-vuelve-a-empezar-al-volve-ipcg
source: "QA guiado de la 2.3, build 13 (30-nov-2026)"
---

# Cuatro bugs de Primeros pasos del QA guiado de la 2.3 (build 13)

Jürgen los vio en el iPhone 14 con la build 13 de TestFlight y pidió resolverlos antes de subir la 14.

## 1 · La foto de la práctica no ofrecía «Usar el recibo de ejemplo»

Medido con `PrimerosPasosFotoYCortesiaUITests` en un iPhone 14 simulado: con el consentimiento de IA ya dado, el botón
faltaba **3 de 3** vueltas; aceptando el aviso en ese momento salía 3 de 3. Causa: `RecordTutorialView` guardaba las
imágenes en un `@State` que la hoja leía solo dentro de su cierre (la trampa de `.sheet(isPresented:)` de
`swiftui-ds.md`). Arreglo: la hoja carga las imágenes en su propio cierre y el `@State` desaparece. Después: 3 de 3 en
los dos caminos, y en el SE.

## 2 · El texto de la «Prueba de cortesía» salía cortado

Medido a 390 × 844: la franja de la **voz** quedaba bajo el borde de la hoja a media altura, con el tirador encima y la
primera línea cortada. La de la foto y la de Yala IA se leían enteras. Causa: en la prueba de cortesía, escuchando, la
fila de la cabecera de `VoiceRecordingView` quedaba vacía («Omitir» está en la franja) y reservaba ~60 pt; el contenido
desbordaba y se cortaba por arriba. Arreglo: esa fila no se pinta cuando está vacía, y fuera de lo entendido la hoja usa
el molde de scroll con alto mínimo (si cabe, igual que siempre; si no, se desplaza). En el SE la franja ya se lee
entera; «Cancelar» y «Listo» quedan debajo y se alcanzan desplazando o estirando la hoja (antes se cortaban igual): card
aparte para 2.4.

## 3 · Con las notificaciones apagadas, pedir un aviso no decía nada

`TutorialPermissionLogic.afterYesRemindMe` daba `.nothing` con el permiso negado. Ahora da `.settingsAlert`, y los
**seis** sitios que piden un aviso (la card decía cinco; el recordatorio de la tarjeta del paso 1 tenía el mismo
patrón) enseñan la alerta de los pagos planificados, «Activa las notificaciones» con «Ir a Configuración», y siguen al
cerrarla (`tutorialRemindMeDeniedAlert`). El atajo de XCUITest pasó dentro de `remindMeChosen()`, con
`-uitest-notifications-denied` para probar la alerta. Pruebas: la regla, el cableado de los seis y que no haya un
séptimo, y `PrimerosPasosAvisoNegadoUITests` (negado → alerta → sigue; permitido → sin alerta).

## 4 · Primeros pasos volvía a empezar al volver a entrar a una cuenta

El marcador de instalación nueva sobrevive a propósito al borrado del cierre de sesión, y la entrada a una cuenta que ya
existe (`AppEntryKind.reentry`) no lo quitaba: el mazo volvía a salir. Ahora esa entrada lo retira
(`SetupChecklistManager.markAsReturningAccount`), con el mismo trato que quien venía de una versión sin la lista; un alta
nueva lo vuelve a poner. Prueba que completa, cierra sesión y vuelve a entrar. **Capa A** (guardar «completado» en la
cuenta): no va en esta tanda; ver la card y el Paso 0 del encargo. Los dos inicios de sesión reales quedan para el
iPhone de Jürgen.

## Hecho cuando

Los cuatro casos tienen su prueba en verde; el 4 se confirma en el iPhone 14 con dos inicios de sesión.
