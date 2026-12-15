Yala
# Mascota Yala IA junto al logo en las Live Activities de voz, Bandeja y registros
card: YAL-454
depende: Yala/mascota-construir-componente-base
toca: YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift, YalaWidgets/LiveActivities24/LiveActivities24Puente.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Atributos.swift, Yala.xcodeproj/project.pbxproj, YalaTests/MascotaLiveActivity/, tickets/backlog/2026-12-14-mascota-construir-live-activity-logo.md, tickets/done/2026-12-14-mascota-construir-live-activity-logo.md
cierre: cierra-sola
esfuerzo: medium

Jürgen autorizó armar y encolar estos encargos el 14-dic (después de las 20:40 Lima, en chat): «Procedamos a armar los encargos». Es la pieza 8 de 11 de la construcción de la mascota Yala IA (ticket de construcción YAL-439: tickets/backlog/2026-12-14-mascota-yala-construir.md en origin/2.4).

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
Esta es la pieza 8 de 11 y necesita el componente de la mascota que construye la pieza «componente-base» (slug mascota-construir-componente-base): arranca cuando esa sesión ya cerró, por el `depende:` de arriba. **No esperes a que se haga merge de ningún PR.** Parte de origin/2.4 si el componente ya está (`git log origin/2.4 -- Yala/App/DesignSystem/Mascota`); si su PR todavía no entró, parte de origin/encargo/mascota-construir-componente-base. Haz **un solo rebase** sobre origin/2.4 justo antes de abrir tu PR y, si el componente aún no está en 2.4, anótalo en «Saltado o asumido sin preguntar». Lee el componente y su nota de cierre antes de escribir nada; no lo modifiques (si necesita un cambio, anótalo para la pieza base en el cierre y trabaja con lo que hay).

## Qué se pide (punto 27; en el index.html de docs/propuestas/2026-12-14-mascota-yala-fiel/ y en img/n20-live.jpg)
1. **Punto 27 (OK con ajuste)**: en las tres Live Activities (voz, Bandeja y registros) el **logo de Yala se queda** y Yala IA va a su lado, arriba a la izquierda, en la pantalla de bloqueo y en la isla dinámica (a 24 pt la silueta de la Gota se reconoce). La cara cambia con lo que pasa: escucha, deja borradores, guarda. Los textos de cada Live Activity no cambian.
2. La mascota vive en la app y los widgets son otro destino: reusa el mecanismo que ya usa la app para compartir código con YalaWidgets (mira cómo llegan hoy los atributos de LiveActivities24). Si hace falta que el destino de los widgets incluya la carpeta Yala/App/DesignSystem/Mascota/, eso es lo único que se toca en project.pbxproj; anótalo. Si el componente trae algo que el destino de widgets no puede compilar, no lo cambies en la carpeta del componente: hazlo con un envoltorio dentro de YalaWidgets y anótalo.
3. Con «Reducir movimiento», sin animar; con la mascota apagada, la Live Activity queda como hoy. La Live Activity no puede leer las preferencias de la app tal cual: pasa el estado «mostrar o no» dentro de los atributos o del contenido de la actividad, o con el mecanismo que ya use la app para eso.
4. El widget (punto 28) queda para la 2.5 con las rachas: no lo construyas.

## Cómo se sabe que está bien
- Capturas reales de las tres Live Activities (simulador con datos ficticios; en el iPhone 14 solo Debug-Dev y sin tocar datos reales), en claro y oscuro, en pantalla de bloqueo y en la isla dinámica.
- El destino de widgets compila y la app compila.
- Pruebas en YalaTests/MascotaLiveActivity/ de la lógica de qué cara sale según el estado.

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
- Al empezar, crea tickets/backlog/2026-12-14-mascota-construir-live-activity-logo.md enlazado a la card YAL-454 (https://linear.app/yala-pe/issue/YAL-454); al cerrar, pásalo a tickets/done/ con su nota (qué se hizo, capturas, «Decidido sin consultar»). No toques el ticket principal tickets/backlog/2026-12-14-mascota-yala-construir.md (YAL-439): su tabla de piezas apunta a este. Todo ticket nuevo lleva su card creada o enlazada (`tablero crear --proyecto Yala --version 2.4 --agente frank`, o la que ya exista: busca con `tablero listar --proyecto Yala --buscar`).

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

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Qué tarjetas son «voz, Bandeja y registros».** Hay cuatro Live Activities: voz, Apple Pay, pago planificado y presupuesto. No existe una «de la Bandeja» propia: la de Apple Pay deja el borrador en la Bandeja y, al guardarlo, dice «Guardado · <gasto> en <cuenta>» (el texto de la maqueta de «Registros»); la del pago planificado lo pasa a registro. ⇒ Mascota en **voz, Apple Pay y pago planificado**. **Presupuesto queda como hoy** (no está entre las tres del encargo; añadirla es una línea).
2. **Qué cara, según el estado** (maqueta: voz = escucha, Bandeja = «creado», registros = «papelito»):
   - Voz: escuchando → `escucha`; en pausa → `reposo`; dejó borradores → `loHizo`; no entendió → `iaNoPudo`.
   - Apple Pay: propone el borrador → `loHizo`; guardado → `primerRegistro` (el papelito); devuelto/deshecho → `reposo`.
   - Pago planificado: vence hoy → `reposo`; pagado → `primerRegistro`; deshecho → `reposo`.
   La regla es una función pura sobre `TarjetaVivaEstado` (tono, terminado, reloj): no hace falta tocar cómo arma la app cada tarjeta.
3. **«Mostrar o no» viaja en los atributos** (`mascota: Bool?`), leído de la preferencia maestra al abrir la tarjeta (la IA misma y los avisos solo miran la maestra). `nil` (una tarjeta abierta antes de actualizar) = sin mascota, como hoy. No en el contenido: los estados que pinta el servidor (Apple Pay 2b) están ya codificados y no lo llevarían.
4. **Sin animar siempre**: una Live Activity no anima un `TimelineView`; se pinta la pose quieta con la cara del gesto, que es lo mismo que pide «Reducir movimiento».
5. **Tamaños**: pantalla bloqueada, lienzo completo a 36 pt junto al logo de 40 (la Gota mide ~27 pt); isla expandida, 26 pt junto al logo de 32 (era 30; bajó tras ver el corte de la isla, ver el ticket); isla compacta, solo el cuerpo a 20 pt junto al logo; isla mínima, el icono de siempre. Sin crecer con el texto (iOS topa la tarjeta en 160 pt).
6. **Color**: la paleta de la maqueta (cuerpo #6063F1). Si en claro se funde con el índigo de la tarjeta, se decide con la captura (lo más robusto) y se anota.
7. **Textos nuevos: ninguno**. La mascota es decoración para VoiceOver; lo que lee sigue siendo la cabecera y el resumen.
8. **pbxproj**: solo se añaden las seis piezas compartibles del componente a la excepción del destino de widgets.
9. **Fuera del `toca:`**: ninguno previsto; si hace falta, se anota.
