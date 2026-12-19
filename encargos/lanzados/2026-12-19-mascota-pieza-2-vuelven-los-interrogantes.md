Yala
# Mascota 2/4: vuelven los «?» y la Gota explica dentro de la hoja de ayuda
---
escrito: 2026-12-19
cierre: cierra-sola
esfuerzo: medium
card: YAL-621
release: no
depende: Yala/mascota-pieza-1-gota-que-habla-y-mas-vivo
toca: Yala/App/DesignSystem/Mascota/MascotaInfoCirculo.swift, Yala/App/Views/Mascota/InfoConMascota.swift, Yala/App/Views/Shared/WidgetHelpCircleLabel.swift, Yala/App/Views/Shared/HintPopoverContent.swift, Yala/App/Views/Shared/InfoHintButton.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift, Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift, Yala/App/Views/Inbox/BandejaEncabezado/BandejaTituloConInfo.swift, Yala/App/DesignSystem/Mascota/GotaQueHabla.swift, Yala/Utils/L10n+Mascota.swift, Yala/Resources/*.lproj/Mascota.strings, YalaTests/Mascota/, tickets/done/mascota-pieza-2-vuelven-los-interrogantes.md
---

Escrito: 2026-12-19, hora de Lima. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4`.

Pieza 2 de 4 de la implementación de la revisión profunda de la mascota (card de la revisión [YAL-618](https://linear.app/yala-pe/issue/YAL-618/revisar-a-fondo-la-presencia-de-la-mascota-con-fable-y-mobbin), PR #1602, mergeado en 2.4). Jürgen aprobó las siete opciones recomendadas («todo lo recomendado está bien») y autorizó encolar la implementación (t2483u, «Encola ambos»). Card de esta pieza: [YAL-621](https://linear.app/yala-pe/issue/YAL-621). Unas 2 h. Depende de `Yala/mascota-pieza-1-gota-que-habla-y-mas-vivo`, que crea la pieza base «la Gota te dice» (`GotaQueHabla.swift`). La siguiente es `mascota-pieza-3-ia-datos-y-chat`.

## Contexto
Esta pieza **sustituye** la decisión del 14-dic («la mascota va dentro del (i) del título y en todos los (i) de la app»): Jürgen pidió regresar los «?». Hoy, con la mascota encendida, `InfoAyudaEtiqueta()` (`MascotaInfoCirculo.swift`) e `InfoConMascota` pintan la Gota de 18–22 pt dentro del botón de ayuda, y al tocar la ayuda de «Tu saldo hoy» se abre la explicación sin la Gota.

Opción aprobada: **3A.** Vuelve el «?» y la Gota te explica dentro de la hoja.

## Qué se pide
1. **Vuelven los «?»:** los botones de ayuda que hoy llevan la Gota dentro vuelven a ser el «?» de siempre (el círculo de `WidgetHelpCircleLabel`), también con la mascota encendida. Hazlo en las piezas compartidas (`InfoAyudaEtiqueta`, `InfoConMascota`) para que cambie en toda la app sin recorrer pantalla por pantalla. Conserva etiqueta de accesibilidad, área táctil, identificadores y la regla de «Mostrar ayudas».
2. **La Gota explica dentro de la ayuda:** al tocar el «?», la ayuda que se abre empieza con la Gota que habla de la pieza 1 (56 pt, a la izquierda, globo del color de las tarjetas con cola) diciendo la explicación, como en la maqueta 3A («Te explico la diferencia entre tu saldo y tu dinero con un ejemplo»):
   - hojas de ayuda de widgets (`WidgetInfoSheet`, que también se abre desde Estadísticas);
   - hoja de «Tu saldo hoy» (`PanelSaldoInfoSheet`);
   - globos de ayuda (`InfoHintButton` → `HintPopoverContent`): si el globo es muy angosto para la Gota de 56 pt, adáptalo sin romper su ancho ni tapar texto;
   - el (i) del título de la Bandeja (`BandejaTituloConInfo`), que vuelve a «?» y cuyo globo muestra la Gota explicando.
   Si otras hojas de ayuda se abren desde `InfoConMascota` o `HeroInfoButton`, basta con que el botón vuelva a «?»; deja anotado en el cierre cuáles quedaron sin la Gota dentro para la pieza 4 o un lote posterior.
3. Con la mascota apagada, todo queda como hoy.
4. Pruebas en `YalaTests/Mascota/`: el botón de ayuda ya no pinta la Gota con la mascota encendida, y las ayudas muestran la Gota que habla solo con la mascota encendida.

## Referencia de diseño · REGLA DURA · MOBBIN EN DISEÑO
- Fuente aprobada: `docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/` en `origin/2.4` (`index.html`, `img/` con las capturas reales y las maquetas recomendadas, `referencias/` con las de Mobbin) y su artifact https://claude.ai/artifact/Ny8CfDeVuojwVs8vH9Kt3c. Nota de cierre de esa revisión: `tickets/done/maquetas-revision-profunda-mascota-fable-mobbin.md`. Míralas antes de construir y reproduce lo aprobado, fiel a la app.
- Todo trabajo de diseño usa Mobbin: consulta el conector de Mobbin para validar los detalles visuales de esta pieza (tamaño, globo con cola, jerarquía, claro y oscuro). Referencias de partida: Duolingo · Duo a la izquierda con globo https://mobbin.com/screens/d191305b-ec16-4ecd-8e1a-41372f5bdea8 · Duolingo · «How are you learning math?» https://mobbin.com/screens/ce101753-63a5-4c96-bf23-33f584d0a4ba · Fable · Scout presentándose grande https://mobbin.com/screens/de7a0c24-1cb0-43fc-b261-c5d679640e68. No inventes referencias. Mobbin es referencia: manda el design system de Yala y la propuesta aprobada.
- La Gota es la de la app (`Yala/App/DesignSystem/Mascota/`), no un dibujo nuevo.

## Reglas vigentes de la mascota (siguen valiendo)
- Se llama «Yala IA». Interruptores de Ajustes de la mascota. Tope de 64 pt en pantallas de uso (56 cabe). Una sola Gota animada por pantalla (la del «+»). Con texto de accesibilidad la Gota se esconde y el texto se queda con el sitio. Con «Ocultar montos», ninguna cifra en lo que dice. Con la mascota apagada, cada pieza vuelve a lo de hoy, sin Gota ni globo. Para VoiceOver se lee «Yala IA: …» y la Gota es decoración.

## Qué NO hay que tocar
- Archivos fuera del `toca:` de esta pieza, salvo que sea imprescindible: si hace falta otro, anótalo en el cierre con el motivo. Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.
- El arreglo de YAL-619 (`gasto-compartido-repartido-vuelve-bandeja`) corre en paralelo: no toques `Yala/Services/Groups/GroupTransactionBridge.swift`, `GroupBridgeRaceCleaner.swift`, `GroupsPendingBridgeResume.swift`, `Yala/App/Logic/GroupDraftFinalizationLogic.swift`, `Yala/Services/DraftService.swift`, `Yala/App/ViewModels/InboxViewModel.swift` ni `Yala/App/AppBootstrapper.swift`, ni la lógica de borradores de gastos compartidos.
- Widgets, Live Activities, ficha de App Store, web, backends, esquemas de CloudKit y cualquier despliegue. No toques los `.ckdb` sin commitear de `~/Yala`. Datos reales de Jürgen: no.
- No toques `Yala/App/Views/Inbox/InboxView.swift`.

## Pruebas y dispositivos
- Pruebas compilando una sola vez: pipeline serial (limpiar simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` sin simulador encendido → encender 1 simulador → correr las pruebas filtradas con `test-without-building` → apagarlo). No solapes compilación, simulador y pruebas.
- Capturas de antes y después en el simulador (Yala Dev, Debug-Dev), en claro y oscuro, guardadas en `capturas/` del worktree y listadas en el resumen de cierre y en la card.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas de seguridad del iPhone 14 de QA: solo Debug-Dev y cuenta `test@yala-app.pe`, sin pedir ni buscar su contraseña; nunca instales encima de la Yala de TestFlight; nunca el iPhone personal de Jürgen; no modifiques datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar; nada en grupos reales; no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real.

## Entrega y cierre
- Rama base `2.4`. Haz un único rebase sobre `origin/2.4` antes de abrir el PR. PR contra `2.4` en auto-merge apenas quede abierto, sin esperar CI ni otros PRs.
- Commits y PR sin firma de IA. En el cuerpo del PR: `Closes YAL-621`.
- Nota de cierre en `tickets/done/` con «Decidido sin consultar», «Saltado o asumido sin preguntar» y «Lección».
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.
- Termina con `/cerrar-total`.



## Paso 0 — decisiones (resueltas en semi, sin consultar: menores y reversibles)

1. **Base:** la pieza 1 (PR 1604) sigue abierta con auto-merge. Construyo encima de su rama y rebaso sobre `origin/2.4` al abrir el PR; si aún no entró, el PR la arrastra y se limpia solo cuando entre.
2. **Dónde cambia el botón:** en `InfoAyudaEtiqueta` e `InfoConMascota` (siempre el «?» o el (i) de cada pantalla). Una sola regla pura, `AyudaConGota`, en `MascotaInfoCirculo.swift`.
3. **Fuera del botón:** los iconos de cabecera con `MascotaInfoCirculo(.gotaSola)` (Barra de pestañas, Conecta tu IA, Favoritos de presupuestos, aviso de límite, Gasto de grupo) y el banner de `GroupDraftFinalizationScaffold` no son botones de ayuda y están fuera del `toca:`: se quedan y se anotan para la pieza 4.
4. **Qué dice la Gota:** saldo, la frase de la maqueta 3A; widgets, «Te explico qué te muestra **<widget>** y cómo leerlo.»; globos, el propio mensaje del globo. Cara `.ayuda`, la de la maqueta. Textos en `Mascota.strings` de los 16 idiomas.
5. **Globo de ayuda (popover de 280 pt):** se conserva el ancho; el título queda arriba sin icono y debajo la Gota que habla con el mensaje; margen interior `md` con la Gota. Quieta (`.mascotaSinAnimar()`): el «+» de detrás ya es la Gota que se mueve.
6. **Mascota apagada:** las hojas y los globos quedan como hoy (la Gota que habla no se pinta, ni su tarjeta).
7. **Hojas sin Gota dentro** (solo cambia el botón): `HeroInfoSheet` de Estadísticas/Registros/Flujo de caja y las ayudas que abren los `InfoConMascota`; se listan en el cierre para la pieza 4.
