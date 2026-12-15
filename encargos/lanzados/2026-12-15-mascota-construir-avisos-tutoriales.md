Yala
# Mascota Yala IA en los avisos y tutoriales: permiso de avisos y cabecera de tutoriales
card: YAL-450
depende: Yala/mascota-construir-componente-base
toca: Yala/App/Logic/TutorialPermissionMoments.swift, Yala/Services/NotificationService.swift, Yala/App/Views/Settings/IntegracionesGuia/IntegracionGuiaView.swift, Yala/App/Views/Tutoriales24/Tutorial24GuiaView.swift, Yala/App/Views/Tutoriales24/Tutorial24FlujoView.swift, Yala/App/DesignSystem/StepGuide.swift, Yala/App/Views/Onboarding/PrimerosPasos/HomeScreenTutorialPages.swift, Yala/App/Views/Mascota/Avisos/, Yala/Utils/L10n+MascotaAvisos.swift, Yala/Resources/*.lproj/MascotaAvisos.strings, YalaTests/MascotaAvisos/, tickets/backlog/2026-12-14-mascota-construir-avisos-tutoriales.md, tickets/done/2026-12-14-mascota-construir-avisos-tutoriales.md
cierre: cierra-sola
esfuerzo: medium

Jürgen autorizó armar y encolar estos encargos el 14-dic (después de las 20:40 Lima, en chat): «Procedamos a armar los encargos». Es la pieza 4 de 11 de la construcción de la mascota Yala IA (ticket de construcción YAL-439: tickets/backlog/2026-12-14-mascota-yala-construir.md en origin/2.4).

## Decisiones finales de Jürgen (14-dic, 20:40 Lima; mandan sobre el ticket, las maquetas y cualquier cosa anterior)
- La mascota es la **Gota** en toda la app y se llama **Yala IA**; el nombre no se puede cambiar. (La revisión legal del nombre sigue abierta y no es de esta pieza: usa «Yala IA» como está decidido.)
- Encabezado compacto de la Bandeja: **opción B**, como la dejó la tercera vuelta.
- Punto 6, borradores de la IA en la Bandeja: **no lleva mascota**. La mascota va **dentro del ícono (i) del título**, y en **todos los (i) de la app**.
- Punto 9, chat de Yala IA: **opción A** (píldoras chicas grises bajo el saludo).
- Punto 21, saldos del grupo: **opción A** (la frase en el total de Compartido).
- Puntos 22, 3, 4, 10, 11 y 27: **OK**. Todo lo demás también está OK, con lo que ya se había decidido.
- Las maquetas tenían textos superpuestos. **Úsalas como guía de intención y no al píxel**: construye con el estilo real de Yala (DS, tipografía, colores, espaciados, chips y botones reales) y **verifica con capturas reales de Yala Dev en el simulador**.

## Base y fuentes
- Rama base: origin/2.4. Maquetas finales (tercera vuelta) en docs/propuestas/2026-12-14-mascota-yala-fiel/ (index.html con el mapa de los 28 lugares, img/ con la captura real y la maqueta de cada punto, fuente/ con las formas y animaciones, referencias/). Segunda vuelta en docs/propuestas/2026-12-14-mascota-yala-lugares/ y primera en docs/propuestas/2026-12-14-mascota-yala/ (solo lectura; no las modifiques). Artifact de la tercera vuelta: https://claude.ai/artifact/7Ebaw92WUB72NWhW5QMWcg
- Lo que hay que cumplir en todas las piezas (del ticket de construcción): se apaga entera en Ajustes › Personalización › Yala IA y por sitio (vacíos, errores y carga; presupuestos e hitos; Grupos), y lo que es la IA misma (chat, voz, borradores, chispa) no se apaga por sitio; nunca encima de un importe, del teclado ni de «Guardar»; con «Ocultar montos», sin cifras; «Reducir movimiento» cambia de cara sin animar; para VoiceOver la mascota es decoración y la burbuja y la chispa («Lo preparó Yala IA») se leen como texto; con texto grande la burbuja crece y baja a su línea y la mascota no pasa de 64 pt en pantallas de uso y, si no cabe, se esconde; nada depende solo del color; el presupuesto pasado y los saldos de Grupos no usan rojo; sin vidrio dentro de listas que se desplazan (.claude/rules/swiftui-ds.md).

## Orden de la construcción
Esta es la pieza 4 de 11 y necesita el componente de la mascota que construye la pieza «componente-base» (slug mascota-construir-componente-base): arranca cuando esa sesión ya cerró, por el `depende:` de arriba. **No esperes a que se haga merge de ningún PR.** Parte de origin/2.4 si el componente ya está (`git log origin/2.4 -- Yala/App/DesignSystem/Mascota`); si su PR todavía no entró, parte de origin/encargo/mascota-construir-componente-base. Haz **un solo rebase** sobre origin/2.4 justo antes de abrir tu PR y, si el componente aún no está en 2.4, anótalo en «Saltado o asumido sin preguntar». Lee el componente y su nota de cierre antes de escribir nada; no lo modifiques (si necesita un cambio, anótalo para la pieza base en el cierre y trabaja con lo que hay).

## Qué se pide (puntos 3, 4 y 26; en el index.html de docs/propuestas/2026-12-14-mascota-yala-fiel/ y en img/)
1. **Punto 3 (OK con ajuste)**: antes del diálogo de iOS, una hoja de Yala IA: «¿Te aviso cuando importe? Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.» Con **dos botones uno al lado del otro y a todo el ancho**, como «Registrar otro / Aceptar» tras guardar un gasto: «Ahora no» y «Activar avisos». Solo si toca «Activar avisos» sale el diálogo de iOS. Sale en el paso de avisos de Primeros pasos y la primera vez que una función los necesita; si dice «Ahora no», no insiste. Nunca antes de que haya un motivo.
2. **Punto 4 (OK con ajuste)**: la **misma cabecera** (la mascota, «Yala IA» y una línea) arriba de **todos** los tutoriales: avisos de banco (guía de Gmail), Apple Pay, Atajos, Face ID y Más › Tutoriales. Una sola vez por pantalla, y la línea dice qué hace y qué no hace Yala; para el de bancos: «Leo los correos de tu banco y te dejo cada gasto en la Bandeja. No muevo dinero ni guardo tus claves.» Los pasos no cambian. Escribe la línea de cada tutorial en el mismo estilo y anótalas en «Decidido sin consultar».
3. **Punto 26 (OK)**: los avisos que manda la IA llevan la cara de Yala IA como remitente («Yala IA: Te dejé 2 borradores listos en la Bandeja.»); los de presupuestos y grupos siguen con el icono de Yala. **Si esto exige una extensión de servicio de notificaciones nueva, un permiso o capacidad nueva, o tocar Info.plist o project.pbxproj, no lo hagas**: déjalo en un ticket con su card, explica qué hace falta en el cierre y sigue con lo demás.
4. El (i) de HomeScreenTutorialPages.swift lo cubre la pieza iconos-info-*; aquí solo la cabecera.
5. Textos nuevos en los idiomas de la app (tabla MascotaAvisos).

## Cómo se sabe que está bien
- Capturas reales de Yala Dev de la hoja de permiso (sin llegar a aceptar el diálogo del sistema en el iPhone 14) y de cada tutorial con su cabecera, en claro y oscuro y con texto grande.
- Con «Ahora no» no vuelve a salir en la misma sesión; los botones se ven uno al lado del otro y llenan el ancho.
- Pruebas en YalaTests/MascotaAvisos/.

## Textos
- Todo texto nuevo, en **los 15 idiomas** de la app: las carpetas *.lproj de Yala/Resources que ya llevan cada tabla de textos (hoy son 16 variantes, con es-419, es-AR y es-ES). La tabla propia va con su archivo L10n+<Nombre>.swift, como en L10n+PrestamoFila.swift, y los textos del toca ya declaran esas rutas. Español neutro latinoamericano en es-419; sin traducciones literales raras.

## Qué NO hay que tocar
- Datos reales de Jürgen. Nada en el esquema de iCloud de producción; si hiciera falta un cambio de esquema, solo Development y se anota en el cierre.
- Simuladores solo con Debug-Dev. En el iPhone 14 de QA no se instala nada encima de la Yala de TestFlight: solo Debug-Dev. Nunca el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. En el iPhone 14: no modificar datos existentes, datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar, nada en grupos reales; no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real.
- Las carpetas de las maquetas (docs/propuestas/) y las sesiones vivas: pantallas-honestas-y-avisos-con-regla y bandeja-convertir-en-transferencia (esta toca Yala/App/Views/Inbox/InboxDraftEditSheet.swift, InboxDraftRowView.swift y su view model). No edites sus archivos.
- Nada fuera del toca salvo ampliaciones puntuales anotadas en el cierre; si crece a más de unos 15 archivos, cierra lo estable con PR parcial y deja un encargo de continuación (con su card). **Nunca** declares ni toques Yala/, YalaTests/ ni tickets/ enteros.

## Pruebas y dispositivos
- Compilar UNA vez con `xcodebuild -jobs 2` (simulador por su id, DerivedData propio) y correr cada prueba filtrada con `test-without-building`; la suite completa una sola vez antes del PR. Las pruebas nuevas van en la subcarpeta de tests del toca.
- Permiso explícito para un segundo simulador o el iPhone 14 de QA por DeviceMCP, solo Debug-Dev y con las reglas de seguridad de arriba. Si el iPhone 14 está ocupado, sigue con simulador.
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de cada lugar, con **capturas reales de Yala Dev** en claro y oscuro, y la lista de lo decidido sin consultar.
- Al empezar, crea tickets/backlog/2026-12-14-mascota-construir-avisos-tutoriales.md enlazado a la card YAL-450 (https://linear.app/yala-pe/issue/YAL-450); al cerrar, pásalo a tickets/done/ con su nota (qué se hizo, capturas, «Decidido sin consultar»). No toques el ticket principal tickets/backlog/2026-12-14-mascota-yala-construir.md (YAL-439): su tabla de piezas apunta a este. Todo ticket nuevo lleva su card creada o enlazada (`tablero crear --proyecto Yala --version 2.4 --agente frank`, o la que ya exista: busca con `tablero listar --proyecto Yala --buscar`).

## Reglas de la sesión
- Nadie contesta preguntas. **Ninguna sesión inventa diseño**: lo que no esté decidido en las maquetas ni en este encargo lo dejas anotado en «Decidido sin consultar» (lo menor y reversible, con la opción más robusta) o en «Saltado o asumido sin preguntar», y no lo construyes si es de diseño.
- Si algo de este encargo contradice el ticket de construcción o las maquetas, gana este encargo (son las decisiones finales de Jürgen); anota la contradicción en el cierre.
- Commits y PR **sin firma de IA**. PR a la rama 2.4 en **auto-merge**; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Las 11 piezas de la construcción (para no pisarse)
- 1. mascota-construir-componente-base · YAL-447 · Mascota Yala IA: la Gota como componente de la app y el (i) con mascota
- 2. mascota-construir-chat · YAL-448 · Mascota Yala IA en el chat: avatar junto a su burbuja y sugerencias sobrias
- 3. mascota-construir-grupos · YAL-449 · Mascota Yala IA en Grupos: empezar, invitar, saldos en el total de Compartido y cuentas claras
- 4. mascota-construir-avisos-tutoriales · YAL-450 · Mascota Yala IA en los avisos y tutoriales: permiso de avisos y cabecera de tutoriales
- 5. mascota-construir-bienvenida-primeros-pasos · YAL-451 · Mascota Yala IA en la bienvenida, Primeros pasos y el primer registro
- 6. mascota-construir-vacios-errores-ajustes · YAL-452 · Mascota Yala IA en pantallas vacías, carga lenta, errores y Ajustes › Yala IA
- 7. mascota-construir-presupuestos-estadisticas-pro · YAL-453 · Mascota Yala IA en presupuestos, estadísticas, hitos y Yala Pro
- 8. mascota-construir-live-activity-logo · YAL-454 · Mascota Yala IA junto al logo en las Live Activities de voz, Bandeja y registros
- 9. mascota-construir-iconos-info-panel-planificacion · YAL-455 · (i) con mascota en Panel, Planificación, Reportes y formularios
- 10. mascota-construir-iconos-info-ajustes-resto · YAL-456 · (i) con mascota en Ajustes, bienvenida, Grupos y el resto de la app
- 11. mascota-construir-bandeja · YAL-457 · Mascota Yala IA en la Bandeja: encabezado compacto y el (i) del título

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Base**: el componente de la pieza 1 ya está en origin/2.4 → se parte de 2.4.
2. **Dónde sale la hoja de permiso (punto 3)**: en todo «Sí, recuérdame» con iOS sin preguntar (`TutorialPermissionMoments.remindMeChosen`: Primeros pasos pasos 1 y 3, asistentes de cuenta y presupuesto, chat guiado). **Corregido al construir:** el paso 4 (pagos) conserva su hoja «¿Te avisamos antes de cada pago?», porque además de pedir el permiso enciende los avisos ya creados y las alertas de presupuesto; solo deja de salir si en la sesión ya se dijo «Ahora no». Las otras hojas previas que ya existen (registros, alerta de presupuesto y pagos fuera de Primeros pasos; el aviso de la guía de correos) se quedan como están: unificarlas es decisión de producto y queda en card.
3. **Cómo se presenta desde una función async**: un pedido compartido y un ancla en el modificador `tutorialRemindMeDeniedAlert` que ya llevan los seis llamadores; si no hay ancla o la hoja no llega a montarse, se cae al diálogo de iOS de siempre (nunca se cuelga).
4. **«Ahora no» no insiste**: en memoria, durante la sesión de la app; además gasta el aviso único de `hasSeenNotificationPrimer` para que otra hoja previa no repita la pregunta.
5. **Mascota apagada**: la hoja sigue (es la explicación del permiso) con la campana en lugar de la Gota; la cabecera de los tutoriales no sale (es la voz de la mascota).
6. **Cabecera (punto 4)**: en el primer paso de cada guía (Integraciones, Tutoriales 2.4), arriba de `YalaStepGuide` (Apple Pay, Face ID, correo) elegida por su `progressID`, y en cada mini tutorial del paso 7 de Primeros pasos. Gota quieta, burbuja sólida (sin vidrio dentro del scroll).
7. **Punto 26 (remitente con la cara de Yala IA)**: exige notificaciones de comunicación (capacidad nueva + Info.plist) → no se hace; ticket con card.
8. **Textos**: tabla `MascotaAvisos` en los 16 `.lproj`.
