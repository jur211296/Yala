---
id: 2026-12-12-fondo-campos-opcion-a-construida
status: done
priority: low
area: "design-system, planning, compartido, conciliador"
created: 2026-12-11
updated: 2026-12-12
source: "encargo 2026-12-12-fondo-campos-tarjeta-yala · card YAL-404 (https://linear.app/yala-pe/issue/YAL-404) · maquetas y decisión en YAL-398 (https://linear.app/yala-pe/issue/YAL-398), PR #1450 · sustituye a tickets/backlog/2026-12-11-fondo-campos-formularios.md"
---

# El fondo de los campos: los formularios nuevos usan la tarjeta de Yala (opción A)

## Qué cambia para quien usa la app

En los temas Oscuro y Liquid Glass (el de fábrica), los editores nuevos de la 2.4 dejan de pintar sus campos
sobre el gris claro de iOS y usan la misma tarjeta que Pago planificado, Cuenta y Ajustes. En Claro no cambia nada.

Editores: Compra en cuotas, Meta (editor y sus hojas de Agregar, Retirar, Usar e interés), Venta en cuotas,
Cobrar una venta, Préstamo a una persona (alta, abono y fecha), Editar fila del conciliador y Pasar a cuotas
una parte del saldo inicial.

## Cómo

- Pieza nueva del DS: `Yala/App/DesignSystem/FondoFilaFormulario.swift`. `YalaFormSection` se escribe igual que
  `Section` (con título, cabecera o pie) y aplica `.yalaFondoFila()` a sus filas, que es
  `.listRowBackground(theme.card)`, lo mismo que `YalaSettingsSection`.
- En cada editor, `Section` → `YalaFormSection` (49 secciones). Nada de lógica, textos ni orden.
- Los controles de iOS dentro de las filas (segmentado, fecha, − +, interruptor) conservan su gris propio.

## Medido (iPhone 17 Pro, iOS 27.2, Yala Dev, píxel de la fila)

| Editor | Tema | Antes | Después |
|---|---|---|---|
| Compra en cuotas | Oscuro | #2C2C2E | #1C1C1F |
| Compra en cuotas | Liquid Glass | #2C2C2E | #10101B |
| Compra en cuotas | Claro | #FFFFFF | #FFFFFF |
| Préstamo a una persona | Oscuro | #2C2C2E | #1C1C1F |
| Préstamo a una persona | Liquid Glass | #2C2C2E | #10101B |
| Préstamo a una persona | Claro | #FFFFFF | #FFFFFF |

Con AX5 (Compra en cuotas, Oscuro) solo crecen las filas: el color sigue en #1C1C1F. El préstamo del banco ya
usaba la tarjeta de Yala (formulario de pagos con `SectionBox`): sin cambio, captura en la carpeta.
Capturas: `capturas/2026-12-12-fondo-campos-opcion-a/`.

## Pin

`YalaTests/FondoCamposFormularios/FondoCamposFormulariosWiringTests` lee todo `Form` de `Yala/App/Views` y exige
`YalaFormSection` y ninguna `Section` a pelo, salvo las dos hojas de configuración del Panel
(`PanelSectionPreferencesSheet`, `PanelSectionsConfigView`). Un control comprueba que el scan ve los ocho editores.
3/3 en verde.

**Mutante:** devolver la primera sección de `VentaCobroSheet.swift` a `Section {` → exit 65, «VentaCobroSheet.swift
tiene una Section a pelo: sus filas salen con el gris de iOS en Oscuro y Liquid Glass». Restaurado, verde.

## Decidido sin consultar

- **Sin material en Liquid Glass**: `theme.card` sólido. Es lo que pinta la tarjeta de Yala medida (#10101B) y lo
  que hace `YalaSettingsSection`; un material en filas que se desplazan va contra la regla de controles sin vidrio.
- **Sin borde `cardBorder` por fila**: `YalaSettingsSection` no lo lleva, y un borde por fila dibuja una reja.
- **Ocho editores, no siete**: `SaldoInicialEnCuotasView` (Pasar a cuotas una parte del saldo inicial, 2.4) tiene
  `Form` con campos y no estaba en la lista. Se incluyó: dejarlo gris era la misma incoherencia que arregla la
  opción A, y el test lo habría señalado.
- **Las filas de error** de cada formulario llevan también la tarjeta: son filas del mismo `Form`.
