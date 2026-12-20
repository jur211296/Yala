Yala
# Mascota 4/4: la Gota habla en cada pestaña
---
escrito: 2026-12-19
cierre: cierra-sola
esfuerzo: medium
card: YAL-623
release: no
depende: Yala/mascota-pieza-3-ia-datos-y-chat
toca: Yala/App/Views/Panel/FinancialScoreCompactCard.swift, Yala/App/Views/Panel/Sections/PanelHealthSection.swift, Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift, Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift, Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift, Yala/App/Views/Groups/GroupSummaryHeader.swift, Yala/App/Views/Inbox/BandejaEncabezado/BandejaTituloConInfo.swift, Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/App/DesignSystem/Mascota/GotaQueHabla.swift, Yala/Utils/L10n+MascotaBandeja.swift, Yala/Resources/*.lproj/MascotaBandeja.strings, YalaTests/MascotaBandeja/, tickets/done/mascota-pieza-4-habla-en-cada-pestana.md
---

Escrito: 2026-12-19, hora de Lima. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4`.

Pieza 4 de 4 de la implementación de la revisión profunda de la mascota (card de la revisión [YAL-618](https://linear.app/yala-pe/issue/YAL-618/revisar-a-fondo-la-presencia-de-la-mascota-con-fable-y-mobbin), PR #1602, mergeado en 2.4). Jürgen aprobó las siete opciones recomendadas («todo lo recomendado está bien») y autorizó encolar la implementación (t2483u, «Encola ambos»). Card de esta pieza: [YAL-623](https://linear.app/yala-pe/issue/YAL-623). Unas 2 h. Depende de `Yala/mascota-pieza-3-ia-datos-y-chat`. Cierra la implementación de las siete opciones.

## Contexto
Jürgen: «Avanzo por la app y no siento su presencia». La propuesta aprobada, pantalla por pantalla, está en `docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/` (sección «Pantalla por pantalla, con lo recomendado»).

Opción aprobada: **7A.** Habla en cada pestaña: cada pestaña tiene siempre una Gota que dice lo más útil del momento.

## Qué se pide
Usa la pieza base «la Gota te dice» (56 pt, a la izquierda, globo del color de las tarjetas con cola) y lo que dejaron las piezas 2 y 3:
1. **Panel:** «Tu salud financiera» deja de ser una tarjeta muda: lo dice la Gota (`FinancialScoreCompactCard`, `PanelHealthSection`). Los consejos del Panel («Pérdida por tipo de cambio», «Para subirla, intenta guardar algo») pasan a la Gota si viven en esos archivos.
2. **Estadísticas:** «Para decidir hoy» sale de la Gota (`ResumenOpcionBViews`), junto al resumen con IA que ya dejó la pieza 3.
3. **Planificación:** el aviso de presupuesto (`MascotaPresupuestoAvisoTarjeta`) y «Presupuestos para ti» (`PresupuestosParaTiView`), donde ya habla en primera persona, crecen de 36 a 56 pt y ganan su globo; cambian la chispa por la Gota donde la lleven.
4. **Compartido:** la frase de quién te debe (`GroupSummaryHeader`, hoy Gota de 28 pt como viñeta) pasa a ser la Gota hablando.
5. **Bandeja:** la explicación del título la dice la Gota, en primera persona (texto sugerido por la propuesta: «Aquí llega lo que apunté por ti: voz, fotos, Apple Pay y pagos que vencen. Revísalo y guárdalo.»), siempre visible como la presencia de la pestaña; en la Bandeja vacía (`BandejaVaciaConMascota`), la Gota habla en vez de ser adorno centrado. En `InboxView.swift` cambia solo la presentación del encabezado y del vacío (`explanatoryText`, `BandejaVaciaConMascota`); nada de lógica de borradores.
6. Una sola Gota animada por pantalla (la del «+» de la pieza 1). Con la mascota apagada, cada pantalla vuelve a la tarjeta de hoy. Sin cifras en lo que dice la Gota con «Ocultar montos».
7. Textos nuevos en primera persona, si hacen falta, en los 16 idiomas.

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

## Pruebas y dispositivos
- Pruebas compilando una sola vez: pipeline serial (limpiar simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` sin simulador encendido → encender 1 simulador → correr las pruebas filtradas con `test-without-building` → apagarlo). No solapes compilación, simulador y pruebas.
- Capturas de antes y después en el simulador (Yala Dev, Debug-Dev), en claro y oscuro, guardadas en `capturas/` del worktree y listadas en el resumen de cierre y en la card.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas de seguridad del iPhone 14 de QA: solo Debug-Dev y cuenta `test@yala-app.pe`, sin pedir ni buscar su contraseña; nunca instales encima de la Yala de TestFlight; nunca el iPhone personal de Jürgen; no modifiques datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar; nada en grupos reales; no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real.

## Entrega y cierre
- Rama base `2.4`. Haz un único rebase sobre `origin/2.4` antes de abrir el PR. PR contra `2.4` en auto-merge apenas quede abierto, sin esperar CI ni otros PRs.
- Commits y PR sin firma de IA. En el cuerpo del PR: `Closes YAL-623`.
- Nota de cierre en `tickets/done/` con «Decidido sin consultar», «Saltado o asumido sin preguntar» y «Lección».
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.
- Termina con `/cerrar-total`.


## Paso 0 — decisiones (resueltas en autónomo, bypass)

Ficheros: `GotaQueHabla.swift` (lado y accesorio lateral), `FinancialScoreCompactCard.swift`, `ResumenOpcionBViews.swift`,
`MascotaPresupuestoAvisoTarjeta.swift`, `PresupuestosParaTiView.swift`, `GroupSummaryHeader.swift`,
`BandejaVaciaConMascota.swift`, `InboxView.swift` (solo `explanatoryText`), `L10n+MascotaBandeja.swift`, los 16
`MascotaBandeja.strings`, `YalaTests/MascotaBandeja/` y la nota en `tickets/done/`. `PanelHealthSection.swift` y
`BandejaTituloConInfo.swift` no necesitan cambios.

1. **Base:** la rama nace de la punta de la pieza 3 (PR en auto-merge, CI en curso): las dos tocan `GotaQueHabla.swift`.
   Rebase único sobre `origin/2.4` antes del PR.
2. **Mascota apagada:** cada vista ramifica y pinta exactamente lo de hoy; no se usa la forma «tarjeta» del componente.
3. **Panel:** la Gota dice «Tu salud financiera está en N.» + el paso + la línea de lo que no ve; el anillo, dentro del
   globo a la derecha; toda la pieza sigue siendo el botón que abre el desglose. «Pérdida por tipo de cambio» vive fuera
   del `toca:`: se queda.
4. **Estadísticas:** un globo por acción, titular en negrita y detalle debajo, con enlace «Ver presupuesto/pagos/
   tendencias ›». El id de la fila va al texto del globo.
5. **Planificación:** aviso y «Presupuestos para ti» con `GotaQueHabla` (56 pt), botones dentro del globo con sus ids.
6. **Compartido:** la frase va en `GotaQueHabla(.grupos)`, misma lógica de cifras ocultas.
7. **Bandeja:** con la mascota, la explicación en primera persona siempre a la vista (interruptor de Yala IA). Bandeja
   vacía: Gota grande (96 pt, 56 con texto de accesibilidad) hablando; mientras habla el vacío, la del título calla (una
   sola Gota diciendo lo mismo). Apagada, la regla de las tres primeras aperturas.
8. **Textos:** 9 claves nuevas en `MascotaBandeja.strings` (la tabla del `toca:`), 16 idiomas.
9. **Mobbin:** sin conector en la sesión; se usan las referencias de Mobbin de la propuesta aprobada.
10. **Capturas antes:** las reales de la propuesta (18-dic, rama 2.4, Yala Dev).
