Yala
# Mascota Yala IA en pantallas vacías, carga lenta, errores y Ajustes › Yala IA
card: YAL-452
depende: Yala/mascota-construir-componente-base
toca: Yala/App/Views/Shared/YalaEmptyState.swift, Yala/App/Views/Shared/SkeletonView.swift, Yala/App/Views/Shared/SyncStatusBanner.swift, Yala/App/Views/Records/Components/RecordsListLoadStates.swift, Yala/App/Views/Settings/PersonalizationSettingsView.swift, Yala/App/Views/Settings/YalaIAMascota/, Yala/Utils/L10n+MascotaVacios.swift, Yala/Resources/*.lproj/MascotaVacios.strings, YalaTests/MascotaVacios/, tickets/backlog/2026-12-14-mascota-construir-vacios-errores-ajustes.md, tickets/done/2026-12-14-mascota-construir-vacios-errores-ajustes.md
cierre: cierra-sola
esfuerzo: medium

Jürgen autorizó armar y encolar estos encargos el 14-dic (después de las 20:40 Lima, en chat): «Procedamos a armar los encargos». Es la pieza 6 de 11 de la construcción de la mascota Yala IA (ticket de construcción YAL-439: tickets/backlog/2026-12-14-mascota-yala-construir.md en origin/2.4).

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
Esta es la pieza 6 de 11 y necesita el componente de la mascota que construye la pieza «componente-base» (slug mascota-construir-componente-base): arranca cuando esa sesión ya cerró, por el `depende:` de arriba. **No esperes a que se haga merge de ningún PR.** Parte de origin/2.4 si el componente ya está (`git log origin/2.4 -- Yala/App/DesignSystem/Mascota`); si su PR todavía no entró, parte de origin/encargo/mascota-construir-componente-base. Haz **un solo rebase** sobre origin/2.4 justo antes de abrir tu PR y, si el componente aún no está en 2.4, anótalo en «Saltado o asumido sin preguntar». Lee el componente y su nota de cierre antes de escribir nada; no lo modifiques (si necesita un cambio, anótalo para la pieza base en el cierre y trabaja con lo que hay).

## Qué se pide (puntos 15, 23, 24 y 25; en el index.html de docs/propuestas/2026-12-14-mascota-yala-fiel/ y en img/02, 04, n18)
Estos sitios se apagan juntos con «Vacíos, errores y carga».
1. **Punto 15 (OK), pantallas vacías**: en YalaEmptyState, Yala IA con cara de «Ayuda» en el sitio del icono gris y un botón al formulario («Registrar un gasto»). Texto de ejemplo: «Aquí verás cómo va tu saldo cuando registres tu primer gasto.» Se va con el primer dato.
2. **Punto 23 (OK), carga y sincronización**: nada al principio; pasados **10 segundos**, Yala IA aparece en el esqueleto y dice «Traigo tus datos de iCloud; puede tardar un poco.»
3. **Punto 24 (OK), errores que no son tuyos**: cara de «Uy» en el sitio del triángulo, con el texto de hoy («No pudimos cargar tus registros»). Nunca en los errores de un formulario.
4. **Punto 25 (OK), Ajustes › Personalización › Yala IA**: pantalla nueva armada con las piezas reales de Ajustes (YalaSettingsList: filas, interruptores y pies): «Soy Yala IA. Elige dónde aparezco.»; interruptor «Mostrar a Yala IA»; fila «Nombre: Yala IA» que **se ve y no se edita**; «Dónde aparece»: Vacíos, errores y carga / Presupuestos e hitos / Grupos; pie: «En el chat, la voz y todo lo que hace la IA siempre está: es Yala IA.» Usa las preferencias que dejó la pieza componente-base. La personalización de color y accesorio de la primera vuelta no tiene maqueta de selector: no la construyas, déjala en un ticket con su card y dilo en el cierre.
5. Textos nuevos en los idiomas de la app (tabla MascotaVacios).

## Cómo se sabe que está bien
- Capturas reales de Yala Dev de un vacío, de una carga lenta (siembra o simulación de 10 s solo en Debug-Dev), de un error de carga y de la pantalla de Ajustes con cada interruptor, en claro y oscuro.
- Apagar «Vacíos, errores y carga» devuelve las tres pantallas a como están hoy; apagar «Mostrar a Yala IA» apaga todo menos lo que es la IA misma.
- Pruebas en YalaTests/MascotaVacios/.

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
- Al empezar, crea tickets/backlog/2026-12-14-mascota-construir-vacios-errores-ajustes.md enlazado a la card YAL-452 (https://linear.app/yala-pe/issue/YAL-452); al cerrar, pásalo a tickets/done/ con su nota (qué se hizo, capturas, «Decidido sin consultar»). No toques el ticket principal tickets/backlog/2026-12-14-mascota-yala-construir.md (YAL-439): su tabla de piezas apunta a este. Todo ticket nuevo lleva su card creada o enlazada (`tablero crear --proyecto Yala --version 2.4 --agente frank`, o la que ya exista: busca con `tablero listar --proyecto Yala --buscar`).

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

## Paso 0 — decisiones (resueltas en autónomo (bypass), modo semi)

1. **Vacíos (punto 15)**: `YalaEmptyState` pinta la Gota en el sitio del icono cuando `muestraMascota(en: .vaciosErroresCarga)`; apagada, el icono de siempre, idéntico. Tamaño 56 pt (estándar) y 28 pt (tarjeta del Panel). Quieta (una sola animada por pantalla y hay listas). Parámetro `mascota:` opcional; por defecto `.ayuda`, y `.error` si el icono es un triángulo/aviso (`exclamationmark…`). `nil` la quita.
2. **Texto y botón del punto 15**: solo en la tarjeta de Saldo de Tendencias del Panel y solo sin ningún registro cargado («Aquí verás…» + «Registrar un gasto» → formulario por el router). Amplía el toca a `TrendsCarouselWidget.swift`. Con la mascota apagada, la tarjeta de siempre.
3. **Errores (punto 24)**: los tres `YalaEmptyState` de error de carga (Registros, Metas, resumen compartible de grupo) llevan la cara «Uy» con su texto de hoy. Ningún error de formulario usa este componente.
4. **Doble mascota en Saldos de un grupo en cero**: ese vacío no lleva Gota (ya está la de «Cuentas claras» de la pieza 3). Una línea en `GroupBalancesView.swift`, fuera del toca.
5. **Carga (punto 23)**: en `PanelDataShapeSkeleton`, pasados 10 s, la Gota «sincronizando» y la frase dentro de la tarjeta grande del esqueleto; VoiceOver lee la frase en vez de «Cargando…». El esqueleto redactado de primera vez no lo lleva (no hay maqueta).
6. **`SyncStatusBanner`**: no se toca (píldora con vidrio de 13 pt; sin maqueta).
7. **Ajustes (punto 25)**: pantalla nueva `YalaIAMascotaSettingsView` empujada desde Personalización (fila «Yala IA» en su propio bloque). Cabecera con la Gota y la frase; con la maestra apagada, la Gota se esconde y los tres interruptores de sitio quedan desactivados.
8. Color/accesorio: ticket aparte con card, sin construir.
