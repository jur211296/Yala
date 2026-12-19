# Cómo revisar un PR de Yala

Yala es una app de finanzas personales: iOS (Swift, SwiftUI, SwiftData) más la web (`webapp/`, `Web/`), el gateway
de IA (`gateway/`) y el conector MCP (`mcp/`). Un error que cambia una cifra o pierde un dato pesa más que cualquier
otra cosa del PR. Las reglas de cada área viven en `.claude/rules/` y en `CLAUDE.md`: léelas cuando el diff toque
su zona, no las repitas en el comentario.

## Qué es `important`

Un defecto que la persona notaría: una cifra mal, un dato perdido o duplicado, un permiso abierto, una pantalla que
no deja terminar. Cada comentario `important` lleva un caso concreto con datos («tarjeta de 5000 con una compra de
1200 en 12 cuotas: la hoja dice 4900 disponibles y son 3800»). Sin ese caso, no es `important`.

## Totales y campos compartidos

Si el PR cambia **qué entra en un total**, **mueve un monto de un campo a otro** o **cambia una fórmula** (saldo,
presupuesto, línea de tarjeta, cuotas, metas, préstamos, lo gastado, «te falta pagar»), busca a **todos** los que
leen ese total o ese campo y di cuáles quedan desalineados:

- iOS: calculadores en `Yala/App/Logic/`, ViewModels, widgets (`YalaWidgets/`, que replica parte de la lógica),
  Live Activities y notificaciones.
- Web: `webapp/` y `shared-core/`.
- IA: el contexto que arma la app para el chat y el gateway (`gateway/`).
- MCP: `mcp/`, con sus pruebas de paridad contra los valores de la app.

Es el error que más se escapa en Yala: la pantalla que el PR toca cuadra y otra, que no toca, deja de cuadrar.

## Invariantes que más duelen

- **Monedas y céntimos.** Antes de sumar montos de divisas distintas se convierten a la principal
  (`.claude/rules/currency-fx.md`); un total que mezcla divisas sin convertir es un bug. Un reparto o un saldo
  cuadra al céntimo; la tolerancia de coma flotante es de medio céntimo, no más.
- **Ingreso o gasto, una sola regla.** Se clasifica por categoría (`TransactionClassificationLogic.isIncome`), no
  por el signo del monto; el signo solo decide sin categoría (`.claude/rules/ingreso-gasto.md`).
- **Fechas.** `DateInterval` incluye los dos extremos: un período que acaba en la medianoche del siguiente cuenta
  ese día dos veces (`CLAUDE.md`, «Cálculos con fechas»).
- **Paridad iOS ↔ web.** Una cifra que la app y la web muestran sale de la misma regla. Si el PR cambia la regla en
  un lado, pregunta por el otro.
- **Supabase: RPC cerradas y permisos.** Toda función nueva lleva `revoke … from public, anon` y concede solo lo
  necesario; una `security definer` comprueba quién llama (miembro del grupo, dueño de la fila). Un borrado que el
  modelo hace con lápida (`deleted = true`) no se abre como `delete`. Una tabla nueva entra con RLS activado.
- **SwiftData y nube.** Una migración no pierde filas ni campos; un borrado no deja huérfanos en la nube; nada de
  `try?` que silencie un error de guardado.
- **Acciones que crean o borran.** Un botón que crea una cuenta, un registro o un pago no puede crearlo dos veces
  con un doble toque ni con una tarea asíncrona que llega tarde.

## Filtro de ruido: esto es `nit`, nunca `important`

- Documentación o comentarios desactualizados.
- Una comprobación defensiva que ya hace quien llama a la función.
- Una decisión explícita de producto o de copy (qué se oculta, qué texto sale, qué se ofrece gratis); si contradice
  otra pantalla, dilo como `nit` y nombra la pantalla.
- Rendimiento sin un caso medible (cuántos registros, cuánto tarda).
- Estilo, nombres y refactors que el PR no pidió.

Si un comentario no cambiaría lo que ve o guarda la persona, no es `important`.
