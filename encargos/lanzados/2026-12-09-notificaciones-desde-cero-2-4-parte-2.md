Yala
# Notificaciones 2.4 desde cero (parte 2 de 3): aprobar el pago desde el aviso, eligiendo cuenta y subcategoría
---
toca: YalaNotificacionAprobar/, Yala.xcodeproj/project.pbxproj, Yala/App/Logic/Avisos24/, Yala/Services/NotificationService.swift, YalaTests/Avisos24Aprobar/, YalaUITests/Avisos24Aprobar/, capturas/2026-12-08-notificaciones-2-4-parte-2/, tickets/backlog/2026-12-08-aprobar-desde-el-aviso-2-4.md, tickets/done/2026-12-08-aprobar-desde-el-aviso-2-4.md, Yala/Resources/de en-GB en es-419 es-AR es-ES es fr it ja nl pl pt-BR pt-PT pt zh-Hans.lproj/AvisosAprobar24.strings
esfuerzo: high
cierre: cierra-sola
card: tablero-aprobar-pago-automatizado-desde-la-notif-3ejh
depende: Yala/notificaciones-desde-cero-2-4-parte-1
---

Pedido de Jürgen (8-dic, 06:35 Lima, t2317u): eligió todas las opciones recomendadas de las maquetas de notificaciones, entre ellas **«aprobar eligiendo cuenta y subcategoría» desde la notificación**, y pidió MUCHO esfuerzo en el diseño, que se vea acorde al resto de la app, que sea lo más intuitivo y útil posible, y texto con la voz de marca. Esta es la **parte 2 de 3**: la vista ampliada de la notificación. Va **después** de la parte 1 (`Yala/notificaciones-desde-cero-2-4-parte-1`, que deja el aviso del pago automático, las categorías de botones fijos y la regla «Aprobar solo si el borrador está completo»). Antes de empezar, lee en `origin/2.4` lo que la parte 1 dejó y construye encima; si la parte 1 no llegó a mergearse, avisa con `BLOQUEANTE:`.

Card: `tablero-aprobar-pago-automatizado-desde-la-notif-3ejh` (Aprobar pago automatizado desde la notificación: cuenta y subcategoría).

## Lo que Jürgen eligió (no lo cambies)
Propuesta **B1** del artifact https://claude.ai/artifact/C8Ca4CspvxCHPKR8NLiciL (fuente `docs/propuestas/notificaciones-2-4/`, ticket `tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md`, sección «Lote 2 (L)»): al aparecer el aviso de un pago automático («Netflix · S/ 44.90 listo para aprobar»), al mantenerlo pulsado o abrirlo, la vista ampliada muestra **chips con las 3 cuentas y las 3 subcategorías más usadas** y dos botones; **«Otra…» abre Yala**. Aprobar guarda el borrador con lo elegido y el aviso se retira. Un borrador sin cuenta o sin subcategoría **no** ofrece «Aprobar». Con el teléfono bloqueado, Face ID.

## Qué se construye (tamaño L)
- **Target nuevo** de extensión de contenido de notificación en `YalaNotificacionAprobar/` (Info.plist, entitlements con el mismo App Group que ya usa `YalaNotificacionSinDuplicar`, vista SwiftUI, textos). Edita `Yala.xcodeproj/project.pbxproj` solo para añadir y enlazar ese target (los grupos de archivos de la app se sincronizan solos); toca lo mínimo y rebasa justo antes de cerrar. Si crear el target exige algo en el portal de Apple (App ID, perfil de aprovisionamiento), **déjalo escrito en el cierre como «Para Jürgen o Dan»** y haz que el proyecto compile en simulador sin eso.
- **Interacción habilitada** en la vista ampliada, con los chips de cuenta y subcategoría y dos botones: **«Aprobar»** y **«Cambiar en Yala»**. Los chips muestran lo sugerido ya elegido; tocar otro lo cambia al instante.
- **Dónde se guarda:** primero comprueba si el almacén de la Bandeja vive en el App Group. Si sí, la extensión lee y escribe el borrador ahí. **Si no, la extensión deja la decisión en una cola del App Group y la app la aplica al abrir o al pasar a primer plano** (idempotente: aplicar dos veces no duplica). Dilo en «Decidido sin consultar». Sin tocar el esquema de CloudKit.
- **Error de guardado:** «No se pudo guardar» + botón «Abrir Yala para terminar»; el borrador conserva lo que se eligió. Nada de mensajes que asusten (voz de marca §4.4).
- El borrador aprobado aparece como gasto guardado igual que si se aprobara en la Bandeja (mismas reglas de duplicados y de aviso retirado; mira `NotificacionSinDuplicar` y `NotificacionesQueSeLimpian`).
- Sin Pro, sin cuenta o con el borrador ya resuelto en otro lado: la vista lo dice con un texto corto y ofrece abrir Yala, sin dejar una acción rota.

## Diseño primero
Misma vara de la parte 1: **se ve como el resto de Yala** y se entiende sin explicación. Reutiliza los chips, colores, tipografías e íconos que la app ya usa (mapea los de la maqueta, índigo de «acción», a los de la app; no metas colores nuevos). Una vista ampliada tiene un alto limitado: que quepa en el iPhone SE y con letra grande sin cortar nada, y que en el Pro Max no se vea vacía. Revisa claro y oscuro, VoiceOver (cada chip dice «cuenta, Visa BBVA 5512, seleccionada»), reducir movimiento, toques de 44 pt, idiomas largos y los estados: borrador completo, sin cuenta, error y ya resuelto. Capturas **antes** (el aviso de hoy, sin acciones) y **después** (vista ampliada, claro y oscuro) en `capturas/2026-12-08-notificaciones-2-4-parte-2/`. Lo que iOS no deja controlar en una notificación (color, letra, ícono, orden del banner) no se promete.

## Texto: voz de marca y palabras simples
`docs/planning/BRAND-VOICE.md` (§2.1, 2.2, 2.3, 2.4, 4.4, §8 frases prohibidas, §10) y `docs/glosario.md`; palabras simples, sin emoji en el título, fechas concretas, nada de «Debes» ni «Es fácil». Textos de la vista en `AvisosAprobar24.strings` (la extensión lleva su copia en su carpeta si el sistema lo exige) en los 16 idiomas. No toques `Avisos24.strings` de la parte 1 salvo que falte una cadena que necesita la app; si pasa, anótalo.

## Criterios de aceptación
- [ ] «Aprobar» desde la notificación guarda el borrador con la cuenta y subcategoría elegidas y el aviso se retira.
- [ ] Un borrador sin cuenta o sin subcategoría no ofrece «Aprobar» en la notificación.
- [ ] «Otra…» y «Cambiar en Yala» abren Yala en ese borrador.
- [ ] Con un error de guardado, el borrador conserva lo elegido y la vista ofrece «Abrir Yala para terminar».
- [ ] Aplicar la misma decisión dos veces no duplica el gasto.
- [ ] La vista se ve bien y como el resto de la app en claro, oscuro, letra grande, iPhone SE y Pro Max.

## Pruebas
Unit en `YalaTests/Avisos24Aprobar/`: elegir y aprobar, cola del App Group aplicada una sola vez, borrador incompleto, borrador ya resuelto. XCUITest en `YalaUITests/Avisos24Aprobar/` de lo que se pueda cubrir (los botones de una notificación del sistema no se pueden tocar desde XCUITest: cubre la lógica y la vista por separado y di qué quedó para el iPhone 14). iPhone 14 por DeviceMCP (no bloquea el merge): acción con el teléfono bloqueado y Face ID; usa un borrador `PRUEBA-…` que borres al terminar, sin tocar datos existentes ni crear nada en Compartido ni en grupos.

## Cómo trabajar
- Base: la rama `2.4`. Worktree propio desde `origin/2.4` y PR contra `2.4`. Antes de las pruebas finales, mira si hay otro PR de 2.4 todavía en CI; si lo hay, espera a que entre y rebasa una sola vez sobre `origin/2.4` con el simulador apagado; si ese CI falla, no esperes: rebasa con lo que haya y sigue. Al terminar, deja el PR en cola de auto-merge y cierra **sin esperar al CI**. Commits y PR van **sin firma de IA**.
- Simuladores permitidos (límite: 2 en la Max, 1 en la Mini). Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar y capturar, apagarlo. Antes de compilar mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- **iPhone 14 (si lo usas, por DeviceMCP):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos que ya existan. Todo dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre. Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Si está ocupado («el iPhone 14 está ocupado por …»), sigue con el simulador; no reintentes en bucle.
- El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- **Ningún despliegue** (CloudKit, Supabase, Worker, gateway): lo hace Dan. Si lo construido necesita un cambio de servidor o de esquema de CloudKit, déjalo escrito y listo (código, pruebas y una nota «Para Dan» en el ticket y en el cierre), sin desplegarlo, y haz que la app funcione sin él.
- Presupuesto de pruebas de interfaz: corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue. Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint. Ninguna espera de más de 3 min sin escribir avance.
- Si creas algún secreto en el Llavero, pásalo a 1Password antes de cerrar (no se espera ninguno).
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». **No inventes decisiones de producto**: lo que Jürgen ya eligió está arriba; lo demás, con la opción recomendada del artifact o del ticket.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. No toques nada fuera de la lista.
- Nada de Markdown como entregable para Jürgen: el cierre es un artifact visual.

## Cierre
- Un solo PR. Informe de cierre como **artifact visual de Claude**, en lenguaje de usuario, con el antes y el después (las capturas), lo que cambia para quien usa Yala, y el link al PR. Secciones **«Saltado o asumido sin preguntar»** y **«Decidido sin consultar»**, cada una con motivo o «Nada». Lista los datos `PRUEBA-…` si tocaste el iPhone 14, y lo que quede «Para Dan».
- Auto-merge al cerrar, sin esperar al CI. Comenta las cards con `tablero comentar` y muévelas según el cierre; la card de arriba pasa a «in qa» a nombre de Jürgen con el link del artifact del cierre.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en semiautónomo, 9-dic-2026)

1. **Base.** La parte 1 (PR abierto contra `2.4`, en cola de auto-merge con el CI corriendo) no ha entrado aún. Trabajo
   encima de su rama y rebaso sobre `origin/2.4` cuando entre; si al cerrar sigue sin entrar, `BLOQUEANTE:`.
2. **Dónde se guarda.** El almacén personal vive en el App Group, pero lo monta la app con el espejo de iCloud y la
   decisión de sesión de cada arranque: abrirlo desde la extensión pondría dos espejos sobre el mismo fichero, y aprobar
   pasa por `DraftService` (duplicados, saldo, widget, avisos). ⇒ **cola del App Group** y la app la aplica: al recibir
   el botón (iOS despierta la app sin abrirla), al abrir el borrador y en cada vuelta a primer plano. Idempotente.
3. **Botones.** «Aprobar» y «Cambiar en Yala» son los botones del sistema bajo la vista (los únicos que piden Face ID
   con el teléfono bloqueado y despiertan Yala sin abrirla); «Aprobar» lleva el monto. Los chips y «Otra…» van dentro
   de la vista. «Recordar en 1 hora» (parte 1) se queda como tercer botón: quitarlo lo dejaría inalcanzable.
4. **Datos de la vista.** La app manda con el aviso una ficha (más usadas, sugerido, textos ya traducidos con el idioma
   de la app). La extensión no lleva tabla de textos propia; los textos viven en `AvisosAprobar24.strings`.
5. **Más usadas.** Molde `CategoryQuickPickLogic.pick` sobre los registros recientes; lo sugerido siempre entre los 3.
6. **Borrador incompleto** (sin cuenta, sin subcategoría, monto estimado o que pide formulario): la vista lo dice en
   una línea y solo ofrece «Completar en Yala». Sin chips.
7. **Sin Pro.** El pago automático y su borrador no piden Pro; aprobar desde el aviso es gratis (nota de B1). No hay
   estado «sin Pro».
8. **Error de guardado.** El borrador guarda lo elegido antes de aprobar; si falla, llega «Netflix sigue en tu Bandeja»
   con su vista ampliada «No se pudo guardar» y el botón «Abrir Yala para terminar».
9. **Duplicados y cuenta archivada.** Mismas reglas que deslizar en la Bandeja: si parece repetido o la cuenta está
   archivada, no se guarda y el aviso pide revisarlo en Yala.
10. **Pruebas de la vista.** XCUITest no toca una notificación: la vista se compila también en la app y una vitrina de
    pruebas (`-uitest-avisos24-aprobar-vista`, solo DEBUG) la enseña para XCUITest y capturas.
