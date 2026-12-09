---
id: 2026-12-08-tutoriales-2-4-parte-3
status: done
priority: medium
area: onboarding
created: 2026-12-08
updated: 2026-12-08
source: Encargo «Tutoriales y guías 2.4 (parte 3 de 3)», secciones «3. Yala IA» y «4. Segundo teléfono» del ticket 2026-12-07-maquetas-tutoriales-2-4 (opciones G1 y S2 de Jürgen, 8-dic). Cards tablero-yala-ia-guia-con-ejemplos-de-como-pedirl-o751, tablero-las-guias-coach-marks-ya-vistas-no-se-re-kags y tablero-guardar-primeros-pasos-completado-en-la-vb5f (solo S2)
---
# Tutoriales 2.4, parte 3: «Cómo pedirle cosas a Yala IA» y guías que no se repiten en el segundo teléfono

## Qué cambia para la persona

- **Yala IA tiene un «?» arriba** (junto a los ajustes de la IA). Abre «Cómo pedirle cosas a Yala IA»: tres pestañas,
  Anotar · Preguntar · Crear, con «Así funciona mejor» (ejemplos que se tocan) y «Mejor evita» (con su porqué). Tocar un
  ejemplo lo escribe en el campo, sin enviarlo; la persona lo cambia y lo envía. Sin conexión el ejemplo queda escrito y la
  hoja lo avisa. Al pie, «¿Tienes problemas?», como en los tutoriales. En la prueba de Yala IA de Primeros pasos no hay
  «?» (allí solo se apunta).
- **«Aprende Yala» › «Cómo pedirle cosas a Yala IA»** deja de decir «Pronto»: dice «Nuevo» (o «Hecho» cuando ya usó Yala
  IA) y abre la misma hoja. Desde ahí, tocar un ejemplo abre Yala IA con él escrito; si falta la presentación o el permiso
  de Yala IA, salen antes, como desde el Panel. Sin Pro, la hoja se lee igual y el ejemplo abre la oferta de Pro.
- **Segundo teléfono (S2):** quien entra con sus datos ya no ve las guías de pantalla ni Primeros pasos, tampoco mientras
  los datos bajan. Si la cuenta llega vacía, las guías vuelven como para alguien nuevo (al minuto de terminar la bajada).

## Por qué volvieron las guías el 13-nov (medido)

En el recorrido del 13-nov (`docs/qa/recorrido-bienvenida-2026-11-13`, escenario E01) Jürgen restauró de iCloud con datos
y pasó por las tres preguntas de la bienvenida. Ese camino (`RestoreRouter` → `.onboarding`) termina como **alta nueva**
(`ContentView.onboardingCover` → `applyEntryOnboardingEffects(.freshInstall)`): no apunta la vuelta y marca la instalación
como nueva. Por eso salieron Primeros pasos (3 de 7) y «Arma tu Panel» / «Tus gráficas viven en Más». **No faltaba ninguna
de esas marcas.** La guía de Ajustes de entonces ya no existe (se retiró el 20-nov). Además, con la vuelta apuntada, las
guías de cada pantalla salían igual mientras se esperaban los datos.

## Qué se tocó

- `Logic/ReturningUserBeginnerTips.swift`: las cuatro guías que faltaban (`accountForm`, `categoriesSettings`,
  `tagsSettings`, `favoritesManage`); las guías quedan apartadas desde que se entra y vuelven si la cuenta llega vacía; y
  el camino del 13-nov se deduce del dato (instalación nueva con registros creados antes del primer arranque de Yala en el
  teléfono). Las guías de `PlaceGuide` no guardan marca propia: las de cada paso dependen de Primeros pasos y la de «días
  después» ya estaba en la lista.
- `Views/Chat/ChatSheetView.swift`: el «?», la hoja y escribir el ejemplo al cerrarla; `initialInput` para abrir el chat
  con un ejemplo escrito.
- `Views/Chat/ComoPedir24/` (la hoja y lo que sigue desde la biblioteca), `Logic/ComoPedir24/` (catálogo, qué hace
  tocar un ejemplo, textos), `Views/Settings/TutorialsListView.swift` (la fila), `ComoPedir24.strings` en los 16 idiomas.
- Pruebas: `YalaTests/ComoPedir24/`, `YalaTests/ReturningUserBeginnerTipsTests.swift`, `YalaUITests/ComoPedir24/`.

## Fuera, y por qué

- **Una línea en `ContentView.swift` (fuera del `toca:`)**: que `onboardingCover` apunte la vuelta cuando termina una
  restauración (`prefilledOnboardingData != nil`) y no la trate como alta nueva. Con lo de esta parte el caso ya queda
  cubierto por el dato; la línea lo haría también para una cuenta con datos y sin registros (solo cuentas y categorías).
- **S1** (guardar lo visto en la cuenta) y **G2** (que Yala responda a un mensaje vago con el ejemplo bien dicho, cambio
  del servidor que despliega Dan): no se eligieron.
- `DataWipeService` no borra las dos marcas nuevas de esta parte (`beginnerTips.reentryHeldKeys`,
  `beginnerTips.broughtDataSettled`): tras «Empezar de cero» en el mismo teléfono, una segunda restauración por las tres
  preguntas no se volvería a deducir (caso raro; fuera del `toca:`).
- TipKit (los consejos del Panel) y las presentaciones de Grupos y de Yala IA no son guías de pantalla: no se tocan.
