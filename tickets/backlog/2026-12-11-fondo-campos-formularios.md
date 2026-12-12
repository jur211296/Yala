---
id: 2026-12-11-fondo-campos-formularios
status: backlog
priority: low
area: "design-system, planning"
created: 2026-12-11
updated: 2026-12-11
source: "Pedido de Jürgen (11-dic-2026): «no estoy 100% seguro que ese gris sea correcto». Card YAL-398 (https://linear.app/yala-pe/issue/YAL-398/maquetas-el-fondo-de-los-campos-de-los-formularios). Maquetas en docs/propuestas/2026-12-11-fondo-campos-formularios/, publicadas en https://claude.ai/artifact/9yZbNtdRwfxvXC8peMnmdx"
---
# El fondo de los campos: los formularios nuevos usan la tarjeta de Yala

Card: [YAL-398](https://linear.app/yala-pe/issue/YAL-398/maquetas-el-fondo-de-los-campos-de-los-formularios).
Maquetas con «hoy vs propuesta» y contraste: `docs/propuestas/2026-12-11-fondo-campos-formularios/index.html`,
publicado en https://claude.ai/artifact/9yZbNtdRwfxvXC8peMnmdx.

> **Lo decide Jürgen.** El ticket trae la opción **A** (la recomendada) por defecto. Si elige B o C en la card, se
> reescribe este ticket antes de construir.

## Qué cambia para quien usa la app

En los temas Oscuro y Liquid Glass (el de fábrica), los editores nuevos de la 2.4 dejan de pintar sus campos sobre un
gris claro de iOS. Usan la misma tarjeta que Pago planificado, Cuenta y Ajustes. En el tema Claro no cambia nada: ahí
los campos ya son blancos.

## Lo que se midió (11-dic-2026, iPhone 17 Pro, iOS 27.2, Yala Dev)

| Superficie | Claro | Oscuro | Liquid Glass |
|---|---|---|---|
| Tarjeta de Yala (`SectionBox` → `solidCard`, `YalaSettingsList`) | #FFFFFF | #1C1C1F | #10101B |
| Filas de un `Form` de iOS en hoja | #FFFFFF | **#2C2C2E** | **#2C2C2E** |
| Fondo de la hoja | #F4F4F6 | #000000 | #060612 |

El gris sale del `Form` del sistema con `.scrollContentBackground(.hidden)`: oculta el fondo de la lista pero deja
el fondo de fila de iOS, que en una hoja oscura es el gris «elevado». Ningún `Form` del repo pone
`.listRowBackground` (medido con grep el 11-dic).

## Alcance (opción A)

Los ocho editores con `Form` que tienen campos de datos:

- `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift`
- `Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift`
- `Yala/App/Views/Planning/Metas24/MetaEditorView.swift`
- `Yala/App/Views/Planning/Metas24/MetaHojas.swift`
- `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift`
- `Yala/App/Views/Planning/VentasEnCuotas24/VentaCobroSheet.swift`
- `Yala/App/Views/Compartido/PrestamosHojas.swift`
- `Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift`

Las dos hojas de configuración del Panel (`PanelSectionPreferencesSheet`, `PanelSectionsConfigView`) también usan
`Form`. Quedan fuera de A salvo que Jürgen diga lo contrario: no tienen campos de texto, y «Configurar panel» es el molde
de la regla de hojas sin gris.

## Cómo (propuesta, a revisar en `/spec`)

- Una sola pieza del DS para el fondo de fila, en el mismo sitio que `YalaSettingsList` (`theme.card`, o material si
  `usesMaterial`, con el borde `cardBorder`), y que cada `Form` la lleve por sección. Así no se copia
  `.listRowBackground(theme.card)` ocho veces.
- Mirar antes `YalaFormRowModifier` (`Theme/ViewModifiers.swift`): ya resuelve material o `theme.card`.
- Los controles de iOS dentro de las filas (selector segmentado, fecha, − +, interruptor) se quedan con su gris propio,
  igual que en el resto de la app.
- Pin: un test de cableado que exija la pieza en todo `Form` de `Yala/App/Views` con campos, para que un editor nuevo
  no vuelva al gris.

## Qué no se toca

- El tema Claro: ya es coherente.
- Pagos planificados, Cuenta, Nuevo registro y Ajustes: ya usan la tarjeta de Yala.
- El texto de ejemplo («Ej. Celular», 1,7-2,5:1): es el gris de iOS en toda la app. Si Jürgen lo quiere más legible,
  va en otro ticket.

## QA

Capturas antes y después de Compra en cuotas y Préstamo en Oscuro y Liquid Glass, y un vistazo a AX5 (solo crecen las
filas; el color no cambia). Lanzar con `-uitest -uitest-reset -uitest-skip-onboarding -uitest-seed tarjeta-limite
-uitest-deeplink scheduledPayments -userTheme 2` (o `8`) y entrar por el chip Cuotas.
