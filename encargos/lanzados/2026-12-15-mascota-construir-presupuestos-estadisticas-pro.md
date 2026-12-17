Yala
# Mascota Yala IA en presupuestos, estadísticas, hitos y Yala Pro
card: YAL-453
depende: Yala/mascota-construir-componente-base
toca: Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift, Yala/App/Views/Shared/AIInsightCardComponents.swift, Yala/App/Views/Statistics/Components/InsightCard.swift, Yala/App/Views/Shared/MilestoneUpgradeSheet.swift, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Subscription/OfertaProBeneficios/OfertaProBeneficiosCard.swift, Yala/App/Views/Subscription/OfertaProBeneficios/OfertaProTodosLosBeneficiosPage.swift, Yala/App/Views/Subscription/ProTrialOfferSheet.swift, Yala/Utils/L10n+MascotaPresupuestos.swift, Yala/Resources/*.lproj/MascotaPresupuestos.strings, YalaTests/MascotaPresupuestos/, tickets/backlog/2026-12-14-mascota-construir-presupuestos-estadisticas-pro.md, tickets/done/2026-12-14-mascota-construir-presupuestos-estadisticas-pro.md
cierre: cierra-sola
esfuerzo: medium

Jürgen autorizó armar y encolar estos encargos el 14-dic (después de las 20:40 Lima, en chat): «Procedamos a armar los encargos». Es la pieza 7 de 11 de la construcción de la mascota Yala IA (ticket de construcción YAL-439: tickets/backlog/2026-12-14-mascota-yala-construir.md en origin/2.4).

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
Esta es la pieza 7 de 11 y necesita el componente de la mascota que construye la pieza «componente-base» (slug mascota-construir-componente-base): arranca cuando esa sesión ya cerró, por el `depende:` de arriba. **No esperes a que se haga merge de ningún PR.** Parte de origin/2.4 si el componente ya está (`git log origin/2.4 -- Yala/App/DesignSystem/Mascota`); si su PR todavía no entró, parte de origin/encargo/mascota-construir-componente-base. Haz **un solo rebase** sobre origin/2.4 justo antes de abrir tu PR y, si el componente aún no está en 2.4, anótalo en «Saltado o asumido sin preguntar». Lee el componente y su nota de cierre antes de escribir nada; no lo modifiques (si necesita un cambio, anótalo para la pieza base en el cierre y trabaja con lo que hay).

## Qué se pide (puntos 11, 13, 14, 16, 17 y 18; en el index.html de docs/propuestas/2026-12-14-mascota-yala-fiel/ y en img/06, n09 a n13)
Presupuestos e hitos se apagan juntos en «Presupuestos e hitos». Lo de IA y Pro lo comunica la mascota, sin molestar.
1. **Punto 11 (OK con ajuste), crear con el asistente**: el banner «Presupuestos para ti» va **a todo el ancho**, con los mismos márgenes y el mismo radio que las tarjetas de presupuesto, y Yala IA a la izquierda: «Te propongo S/ 900 al mes para Comidas.» Tocar abre el asistente.
2. **Punto 13 (OK), estadísticas con IA**: el resumen de la IA en Estadísticas › Resumen lleva la cara de Yala IA en lugar de la chispa; el texto de hoy, firmado por Yala IA.
3. **Punto 14 (OK), hitos**: al llegar a 10, 50 y 100 registros, Yala IA celebra asomada al anillo del hito, sin «¡increíble!» ni comparaciones. Las rachas llegan con la 2.5: no las construyas.
4. **Punto 16 (OK), presupuestos cerca y pasados**: una tarjeta a todo el ancho arriba de la lista, con Yala IA serena: «Movilidad pasó por S/ 3,030. ¿Lo ajustamos o lo dejas así este mes?» con «Ajustar» y «Dejar así». Sale al entrar a Presupuestos tras cruzar el 90 % o el 100 %, una vez por presupuesto y período, y **nunca en rojo**. No toques la lógica de avisos y límites del presupuesto (la sesión «pantallas-honestas-y-avisos-con-regla» la está cambiando): léela, y si necesitas un dato nuevo, ponlo en un archivo propio de tu pieza.
5. **Puntos 17 y 18 (OK), Yala Pro**: Yala IA presenta la oferta Pro en el sitio de la estrella («Te aviso 2 días antes de que termine la prueba.») y, junto al icono de cada función Pro, dice lo que hace esa función, no lo que te pierdes. **Nunca** en la hoja de cobro de Apple, al cancelar ni con cuentas atrás.
6. Textos nuevos en los idiomas de la app (tabla MascotaPresupuestos).

## Cómo se sabe que está bien
- Capturas reales de Yala Dev de cada caso en claro y oscuro (datos ficticios sembrados): banner, resumen con IA, hito, presupuesto cerca y pasado, oferta Pro y una función Pro.
- La tarjeta del 16 sale una sola vez por presupuesto y período, y no usa rojo.
- Pruebas en YalaTests/MascotaPresupuestos/.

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
- Al empezar, crea tickets/backlog/2026-12-14-mascota-construir-presupuestos-estadisticas-pro.md enlazado a la card YAL-453 (https://linear.app/yala-pe/issue/YAL-453); al cerrar, pásalo a tickets/done/ con su nota (qué se hizo, capturas, «Decidido sin consultar»). No toques el ticket principal tickets/backlog/2026-12-14-mascota-yala-construir.md (YAL-439): su tabla de piezas apunta a este. Todo ticket nuevo lleva su card creada o enlazada (`tablero crear --proyecto Yala --version 2.4 --agente frank`, o la que ya exista: busca con `tablero listar --proyecto Yala --buscar`).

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

1. **Base**: `origin/2.4`; el componente de la pieza 1 ya está ahí. No se modifica.
2. **Sitios**: presupuestos, estadísticas e hitos miran `muestraMascota(en: .presupuestosHitos)`; la oferta y la función Pro, `.pro` (solo la maestra). Apagada, cada lugar vuelve a como era.
3. **Punto 11**: banner sin margen extra (mismo ancho y radio `DS.Radius.md` que `BudgetRowView`), Gota «propone» a la izquierda. La frase con monto sale de la primera candidata local de «Presupuestos para ti» y solo con Pro (sin Pro el asistente pide Pro: no se le promete lo que no abre). Sin candidata o sin Pro, el texto de hoy. Con «Ocultar montos», «Tengo una propuesta para X.». Cálculo diferido un cuadro y guardado por `dataVersion`.
4. **Punto 13**: `InsightCard` gana `firmaYalaIA`; el resumen (`ai_hero`) lo usa: Gota en reposo en lugar de la chispa y VoiceOver lee «Yala IA: …». Una línea en `InsightsTabView` (fuera del toca).
5. **Punto 14**: Gota «hito» animada, asomada arriba a la derecha del anillo. Con la mascota, los textos de 50 y 100 cambian a versiones sin «¡Impresionante!» ni «Eres un experto» (tabla propia); el de 10 no compara y se queda. Sin rachas.
6. **Punto 16**: lógica pura y vista en archivos propios (`MascotaPresupuestoAviso*`). Elegible: activo, no «Único», período en curso, ≥ 90 % (cerca) o > 100 % (pasado). Una vez por presupuesto, período y nivel; se marca vista al aparecer (UserDefaults, este dispositivo). Solo una tarjeta a la vez, la pasada primero. «Ajustar» abre el editor de ese presupuesto; «Dejar así» la cierra. Sin rojo: superficie de tarjeta, Gota serena. Cerca usa la Gota en reposo (no hay estado «cerca» en el componente). «este mes / esta semana / este año» según el tipo.
7. **Punto 17**: la Gota «insigniaPro» sustituye a la estrella en la cabecera del paywall/oferta (`ProPaywallHeader`, fuera del toca) y en la oferta de Primeros pasos (`SetupCompleteTrialOfferSheet`, fuera del toca). «Te aviso 2 días antes de que termine la prueba.» solo si el aviso se puede agendar de verdad (permiso + plan con prueba); si no, nada (no se promete).
8. **Punto 18**: la maqueta es la hoja de función Pro (`UpgradePromptSheet`, fuera del toca): Gota junto al icono de la función; lo que hace la función lo dice el ejemplo que ya existe (voz y foto). `OfertaProBeneficiosCard`/`TodosLosBeneficiosPage` no cambian: ya dicen qué hace cada función y una Gota por fila sería ruido.
9. **Textos**: tabla `MascotaPresupuestos` en las 16 carpetas, con `L10n+MascotaPresupuestos.swift`.
10. **Pruebas**: lógica del punto 16 (umbral, una vez, sin «Único», período cerrado), frases (montos ocultos), sitio apagado, textos en los 16 idiomas.
