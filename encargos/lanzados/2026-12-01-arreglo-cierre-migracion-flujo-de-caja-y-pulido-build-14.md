# Arreglar el cierre al abrir por la migración de líneas del flujo de caja y tres pulidos de la build 14
---
toca: Yala/Services/CashFlowOverrideLineMigration.swift,Yala/App/AppBootstrapper.swift,YalaTests/CashFlowOverrideLineMigrationTests.swift,YalaTests/ArregloCierreYPulidoBuild14/,Yala/App/Views/Transactions/,Yala/App/Views/Onboarding/WelcomeConversationView.swift,Yala/App/ContentView.swift,tickets/backlog/2026-12-01-arreglo-cierre-migracion-flujo-de-caja-y-pulido-build-14.md,tickets/done/2026-12-01-arreglo-cierre-migracion-flujo-de-caja-y-pulido-build-14.md
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (1-dic, 6:08, «sí»): un lote con el cierre de la app al abrir y tres pulidos chicos del barrido de la build 14. Base `2.3`.

## Contexto
- Cierre al abrir (Sentry YALA-IOS-18, nuevo el 30-nov 17:43 Lima, https://yala-is.sentry.io/issues/7875506104/): EXC_BREAKPOINT sin manejar en `CashFlowOverrideLineMigration.swift:88` (`migrateIfNeeded`), llamado desde `AppBootstrapper.swift:601` al arrancar, pantalla panel. Release 2.3+13, TestFlight, iPhone14,7, iOS 27.2.1. Los datos salen del correo de alerta; no hay conector de Sentry. Card: «La app se cierra al abrir en la migración de líneas del flujo de caja».
- Pulido 1: Nuevo registro, el botón «Guardar» enseña el importe de 4 cifras sin coma de miles (S/ 1049.50) mientras el campo dice 1,049.50. El campo agrupa siempre; el botón usa el formato del idioma. Mismo número, dos formas en la misma pantalla.
- Pulido 2: en la hoja «Categoría» de Nuevo registro, «Supermerca-dos y tiendas» se parte con guion a tamaño de texto normal (iPhone 14). El PR 1247 ya tiene una pieza común (`TextoSinPartirPalabras`) que la rejilla de categorías no usa.
- Pulido 3: Bienvenida › Entrar con iCloud privado › Traer mis datos con el perfil a medias: el resumen saluda con el nombre guardado, pero la conversación de tres preguntas vuelve a preguntarlo (`prefilledOnboardingData` se guarda en `ContentView` pero `WelcomeConversationView` no lo recibe).

## Qué se pide
1. Cierre al abrir: encuentra la causa real (la línea 88 y qué dato del iPhone del tester la dispara), arréglalo para que la migración nunca se caiga con datos inesperados, con una prueba que reproduzca el caso. Si no puedes reproducirlo con certeza, deja la guarda más segura posible y dilo en el cierre. No borres ni reescribas datos del usuario para evitar el fallo.
2. Pulido 1: el campo y el botón enseñan el mismo importe y el mismo separador para 4, 5 y 7 cifras, con prueba.
3. Pulido 2: ninguna palabra de la rejilla de categorías se parte con guion en iPhone 14 y SE a tamaño normal; si no cabe, baja de tamaño o va a dos líneas por palabras, con prueba.
4. Pulido 3: tras «Traer mis datos» con el perfil a medias, la conversación propone el nombre (y la moneda si la copia la trae), con prueba.
5. Cada card del lote pasa a done con evidencia (o in qa para Jürgen solo si de verdad exige un iPhone real, con guion corto). Enlaza o crea la card de todo ticket nuevo que salga.
6. Pruébate solo al máximo, con simulador (uno solo en la Mini), tests y capturas, siguiendo el criterio de /barrido-qa. Si el cambio se ve, deja `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre. Puedes usar el iPhone 14 conectado por DeviceMCP si es mejor que el simulador.
7. Informe de cierre como artifact visual de Claude.

## Qué NO hay que tocar
- Nada fuera de `toca:`. No toques los `.ckdb` de CloudKit sin commitear. No cambies esquemas de CloudKit ni de la base de datos del gateway. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- Pruebas nuevas en verde, la migración no se cae con el caso del crash, y las cuatro cards en done (o in qa con guion). PR contra `2.3` en auto-merge; espera como máximo ~5 min por si choca y cierra sin esperar el CI.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones (resueltas por Frank en semi, sin consulta: el encargo ya las toma)

**Medido antes de decidir**
- Cierre: el `.ips` del iPhone 14 (30-nov 17:42:22, build 2.3 (13)) simbolizado con el dSYM del archivo de la build 13
  da `CashFlowOverrideLineMigration.migrateIfNeeded` línea 88 (`context.fetch`) ← cierre #13 de `bootstrap` (tarea 16.4.9).
  Los rastros del evento de Sentry: `account/delete` a las 22:42:08 UTC, `push/unregister`, arranque nuevo a las 22:42:11
  (tasas) y el cierre a las 22:42:22. Es el cambio de almacén en caliente al borrar la cuenta en la nube: la tarea del
  arranque viejo, que seguía esperando la sincronización, leyó del almacén soltado. Mismo mecanismo que la card 7e60.
  **No hay dato del usuario que lo dispare.**
- Pulido 1: el botón formatea con `NumberFormatter` del idioma, y en español 4 cifras no se agrupan («1049.50»); el campo
  agrupa cada 3 siempre (`AmountInputHelper.filterAmountInput`).
- Pulido 2: `SubcategoryGridItem` usa `Text` con 2 líneas y `minimumScaleFactor(0.8)`; iOS parte la palabra antes de
  encoger. La hoja es la misma en 10 pantallas (Nuevo registro, Bandeja, Yala IA, pagos…).
- Pulido 3: `WelcomeConversationLogic` ya sabe proponer lo restaurado; la vista no lo recibe. El test E03 fija lo
  contrario (decisión del 13-nov: «que pregunte todo»).

**Decisiones**
1. Cierre: la guarda va en la puerta común de las 17 tareas diferidas del arranque (`awaitPersonalStoreReady(for:)`), no
   solo en la migración: tras esperar, si el contexto ya no es el del almacén montado, la tarea no hace nada (la hace el
   arranque nuevo). Comparación por identidad (`container.mainContext === context`), sin retener el contenedor. No se
   borra ni reescribe ningún dato. La migración no cambia: con datos raros no se caía.
2. Pulido 1: el botón arma el número con la misma regla del campo (agrupa cada 3 con el separador del idioma). Solo ese
   botón; el formato del resto de la app no se toca (va a «Encontrado»).
3. Pulido 2: pieza centrada en `Transactions/Components` que reusa la lógica de `TextoSinPartirPalabras`: si la palabra
   más larga cabe, el texto de siempre; si no, dos líneas partidas por palabras y la línea que no cabe baja de letra.
4. Pulido 3: la conversación sigue preguntando las tres cosas (respeta «que pregunte todo»), pero PROPONE el nombre y la
   moneda de la copia. Se actualiza el pin E03, fuera del `toca:`, porque fija justo lo que el encargo cambia.
5. Pruebas: unitarias por arreglo en `YalaTests/ArregloCierreYPulidoBuild14/`; capturas antes/después del pulido 1 y 2 en
   el simulador. El cierre no se reproduce en el simulador (allí el almacén monta con espejo y el cambio en caliente se
   salta, regla de swiftui-ds); se prueba la puerta con un cambio de contenedor simulado.
6. Otra sesión declarada sobre `AppBootstrapper` y `ContentView` (groups-entry, 10-sep): rama sin PR abierto. Se sigue.
