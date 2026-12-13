Yala
# Fondo de los campos: los siete editores nuevos de la 2.4 con Form usan la tarjeta de Yala en Oscuro y Liquid Glass (opción A)
card: YAL-404
toca: Yala/App/DesignSystem/FondoFilaFormulario.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/App/Views/Planning/Metas24/MetaEditorView.swift, Yala/App/Views/Planning/Metas24/MetaHojas.swift, Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift, Yala/App/Views/Planning/VentasEnCuotas24/VentaCobroSheet.swift, Yala/App/Views/Compartido/PrestamosHojas.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift, YalaTests/FondoCamposFormularios/, tickets/backlog/2026-12-11-fondo-campos-formularios.md, tickets/done/2026-12-12-fondo-campos-opcion-a-construida.md, capturas/2026-12-12-fondo-campos-opcion-a/
cierre: cierra-sola
esfuerzo: medium

## Contexto
Jürgen vio que los editores nuevos de la 2.4 pintan sus campos sobre un gris claro de iOS y pidió maquetas (card YAL-398, PR #1450, ya mergeado). Eligió la **opción A**: en los temas Oscuro y Liquid Glass (el de fábrica), los formularios nuevos dejan el gris y usan la misma tarjeta de Yala que Pago planificado, Cuenta y Ajustes. En Claro no cambia nada.

Todo está en el ticket «tickets/backlog/2026-12-11-fondo-campos-formularios.md» (léelo entero antes de empezar) y en las maquetas «docs/propuestas/2026-12-11-fondo-campos-formularios/index.html» (artifact https://claude.ai/artifact/9yZbNtdRwfxvXC8peMnmdx). Lo medido el 11-dic (iPhone 17 Pro, iOS 27.2, Yala Dev):

| Superficie | Claro | Oscuro | Liquid Glass |
|---|---|---|---|
| Tarjeta de Yala (SectionBox → solidCard, YalaSettingsList) | #FFFFFF | #1C1C1F | #10101B |
| Filas de un Form de iOS en hoja (lo que hay hoy) | #FFFFFF | #2C2C2E | #2C2C2E |
| Fondo de la hoja | #F4F4F6 | #000000 | #060612 |

El gris sale del Form del sistema con .scrollContentBackground(.hidden): oculta el fondo de la lista pero deja el fondo de fila de iOS. Ninguno de estos editores pone .listRowBackground. Referencias que ya hacen lo correcto: YalaSettingsSection en Yala/App/DesignSystem/SettingsList.swift (.listRowBackground(theme.card)) y YalaFormRowModifier en Yala/App/Theme/ViewModifiers.swift (material si theme.usesMaterial; si no, theme.card).

Cambio respecto del ticket: el ticket lista ocho editores, pero en origin/2.4 PrestamoBancoEditorView.swift ya no tiene Form: abre ScheduledPaymentEditorView con SectionBox (la tarjeta de Yala). Queda fuera; solo compruébalo en una captura «después» del préstamo del banco y anótalo. Si todavía se ve gris, no lo arregles aquí: crea una card y anótala.

## Qué se pide
1. Una sola pieza del DS en un archivo nuevo, Yala/App/DesignSystem/FondoFilaFormulario.swift: el fondo de fila de un Form igual a la tarjeta de Yala (theme.card, o material si theme.usesMaterial, con el borde cardBorder si la tarjeta lo usa), aplicable por sección (por ejemplo un modificador .yalaFondoFila() o un Section envoltorio). Reusa lo que ya resuelven YalaSettingsSection y YalaFormRowModifier; no copies .listRowBackground(theme.card) siete veces. No edites SettingsList.swift ni ViewModifiers.swift.
2. Aplícala a cada sección con campos de los siete editores: CompraEnCuotasEditorView, MetaEditorView, MetaHojas, VentaCuotasEditorView, VentaCobroSheet, PrestamosHojas (préstamos a personas) y ConciliadorEditarFilaSheet. Cambio mínimo en cada uno: solo el fondo de fila; nada de lógica, textos ni orden de campos.
3. Los controles de iOS dentro de las filas (selector segmentado, fecha, − +, interruptor) se quedan con su gris propio, igual que en el resto de la app.
4. Pin: test de cableado en YalaTests/FondoCamposFormularios/ que lea las fuentes de Yala/App/Views y exija la pieza en todo Form con campos (con lista explícita de exclusiones: PanelSectionPreferencesSheet, PanelSectionsConfigView y los Form sin campos de datos), para que un editor nuevo no vuelva al gris. Mutante: quita la pieza de un editor, confirma que el test falla y déjalo en la nota de cierre.
5. Como es convención del repo, borra el ticket de backlog (tickets/backlog/2026-12-11-fondo-campos-formularios.md) y escribe la nota de cierre en tickets/done/2026-12-12-fondo-campos-opcion-a-construida.md, que enlaza YAL-404 y YAL-398.

## Qué NO hay que tocar
- El tema Claro: ya es coherente. Compruébalo en capturas, no lo cambies.
- Pagos planificados, Cuenta, Nuevo registro, Ajustes ni PrestamoBancoEditorView: ya usan la tarjeta de Yala.
- Las hojas de configuración del Panel (PanelSectionPreferencesSheet, PanelSectionsConfigView): fuera de la opción A.
- El texto de ejemplo («Ej. Celular»): es el gris de iOS en toda la app; si hace falta, va en otro ticket.
- No inventes diseño: ni contornos en los campos (eso era la opción C), ni colores nuevos, ni cambios de tipografía o espaciado. Es exactamente la opción A.
- La lógica de cuotas: hay sesiones en la cola que tocan CompraEnCuotasEditorView.swift (cuotas-ya-iba-en-cuotas, cuotas-con-intereses, cuotas-editar-conserva-primera-cuota). Tu cambio ahí es solo el fondo de fila; si al rebasar hay conflicto, conserva lo de ellas y vuelve a poner solo la pieza.

## Cómo se sabe que está bien
- Los siete editores muestran la tarjeta de Yala (#1C1C1F en Oscuro; #10101B o material en Liquid Glass) como fondo de los campos; en Claro siguen blancos.
- Capturas antes y después de Compra en cuotas y Préstamo a una persona en Oscuro y Liquid Glass, Claro de Compra en cuotas (sin cambio) y un vistazo con AX5 (solo crecen las filas; el color no cambia). Lanza con -uitest -uitest-reset -uitest-skip-onboarding -uitest-seed tarjeta-limite -uitest-deeplink scheduledPayments -userTheme 2 (o 8) y entra por el chip Cuotas.
- El test de cableado pasa, y su mutante lo hace fallar.
- PR en auto-merge con «Part of YAL-404» en el cuerpo.

## Reglas
- Base origin/2.4. Compila una vez (build-for-testing) y corre solo los tests filtrados de lo tuyo (YalaTests/FondoCamposFormularios/) sin recompilar.
- Pipeline serial: limpiar, build con -jobs 2 sin simulador booteado, bootear 1 simulador, tests y capturas, apagar.
- Simulador con Yala Dev (test@yala-app.pe; no pidas ni busques su contraseña). Permiso para un segundo simulador (tope 2 en la Max y 1 en la Mini) o para el iPhone 14 por DeviceMCP.
- iPhone 14 (es la cuenta real de Jürgen, con TestFlight): no modifiques datos existentes; datos de prueba solo como PRUEBA-… y bórralos antes de cerrar; nada en Compartido ni en grupos; no cierres sesión, no restaures y no desinstales, reinstales ni actualices TestFlight; no conectes ni desconectes integraciones; sin pagos reales. Si sale «el iPhone 14 está ocupado», sigue con el simulador. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Al lanzar y al cerrar: borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores que usaste. Sin preguntar.
- Entregable visual: artifact de Claude con las capturas antes y después (las «antes» ya están en ~/Claude/entregas/2026-12-11-maquetas-fondo-campos-formularios/evidencia/; repítelas si cambió la pantalla) y el resultado del test y su mutante. Las capturas van en capturas/2026-12-12-fondo-campos-opcion-a/. Nunca Markdown ni PDF como entregable.
- Objetivo ~2 h. Si se alarga, entrega primero la pieza del DS con Compra en cuotas y Préstamo a una persona, y deja encargo de continuación para el resto.
- Si encuentras otro problema, crea una card nueva para cada ticket nuevo y anótala.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Forma de la pieza** → `YalaFormSection` (mismas formas de escribir que `Section`) que aplica `.yalaFondoFila()`
   (`.listRowBackground(theme.card)`) a sus filas. Cambio por editor: `Section` → `YalaFormSection`, nada más.
2. **¿Material en Liquid Glass?** → No: `theme.card` sólido, como `YalaSettingsSection` y la tarjeta medida
   (#10101B). Material en filas que se desplazan va contra la regla de controles sin vidrio.
3. **¿Borde `cardBorder`?** → No por fila: `YalaSettingsSection` no lo lleva y un borde por fila hace reja.
4. **Octavo editor fuera de la lista** (`SaldoInicialEnCuotasView`, Form con campos, 2.4) → se incluye: dejarlo gris
   es la incoherencia que arregla la opción A, y el pin lo señalaría.
5. **Filas de error** dentro del Form → también con la tarjeta (son filas del mismo Form).
6. **Capturas «antes»**: la carpeta citada no existe → se sacaron de nuevo sobre origin/2.4.
7. **AX5** → se sube el texto con la hoja abierta (`simctl ui content_size`): a AX5 los chips de Planificación no
   caben y la navegación por axe no llega al botón.
8. **`cuotas-2-4.json`** → no se toca (lastVerified ya es 12-dic, y dos PR abiertos chocan ahí); la pieza tiene
   área propia, `qa/coverage/fondo-campos-formularios.json`.
