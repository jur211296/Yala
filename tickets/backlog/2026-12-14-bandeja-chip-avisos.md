---
id: 2026-12-14-bandeja-chip-avisos
status: backlog
priority: medium
area: inbox
created: 2026-12-14
updated: 2026-12-14
source: Pedido de Jürgen (14-dic-2026, 08:38 Lima). Card YAL-431 (https://linear.app/yala-pe/issue/YAL-431/bandeja-construir-el-chip-avisos-entre-pendientes-y-archivados-espera). Maquetas en docs/propuestas/2026-12-14-bandeja-chip-avisos/ (card YAL-430, https://linear.app/yala-pe/issue/YAL-430/bandeja-chip-avisos-entre-pendientes-y-archivados-maquetas).
---
# Bandeja: chip «Avisos» entre Pendientes y Archivados

Card: [YAL-431](https://linear.app/yala-pe/issue/YAL-431/bandeja-construir-el-chip-avisos-entre-pendientes-y-archivados-espera).
Maquetas con «hoy vs propuesta»: `docs/propuestas/2026-12-14-bandeja-chip-avisos/index.html` publicado en
https://claude.ai/artifact/Hf7f7LvEzkVZ74S9J1jBqA (lo que Jürgen guarde en el artifact manda sobre este ticket).

**Espera la elección de Jürgen.** No se encola hasta que elija variante. Lo de abajo describe la recomendada (B).

## Qué pasa hoy (medido en `origin/2.4`, 14-dic-2026)

- La Bandeja tiene dos chips, Pendientes y Archivados (tres si «De tu IA» está activo: `InboxFilter`, `InboxViewModel`).
- Los avisos guardados salen como la sección «Avisos · N sin leer» **encima** de la lista de Pendientes
  (`InboxView.showsAvisos24`, `Avisos24InboxSection`): dos tarjetas con «Abrir» y «Descartar», más «Ver los N», que
  abre la lista completa en una hoja (`Avisos24ListView`). Empujan hacia abajo lo que hay que guardar.
- Un aviso pasa a leído al tocarlo (`openAviso24` → `marcarLeido`), al tocar su notificación de iOS
  (`marcarLeidoPorDestino`) o con «Marcar todo como leído» de la hoja.
- Los avisos viven en un JSON del App Group (`AvisosGuardados24Almacen`), 30 días y 100 como mucho; no se sincronizan.

## Qué se pide

1. Un tercer chip **Avisos** entre Pendientes y Archivados, con el número de **no leídos** (como Pendientes lleva el suyo).
2. En el chip van los avisos que **no son una transacción por guardar**. Lo que **vence** (pagos planificados, tarjeta)
   **sigue en Pendientes**. La tabla de clasificación por tipo está en las maquetas (sección «Regla»): en código, una
   propiedad nueva de `TipoAviso24` (p. ej. `vaEnPendientes`) que valga `true` para `venceHoy`, `vencido`,
   `venceProximo`, `resumenPagos` y `tarjeta`.
3. La sección «Avisos · N sin leer» desaparece de Pendientes. En su lugar, solo si hay avisos de vencimiento, una franja
   corta «Por vencer» con esos avisos (que no cuentan en el número del chip Avisos).
4. «Guardar los N listos» solo en Pendientes y De tu IA (como hoy). En Avisos su sitio lo ocupa «Marcar todo como leído»
   cuando hay no leídos. En Archivados, nada (como hoy).

## Variante recomendada (B · lista compacta por día)

- Filas de una línea y media agrupadas por «Hoy», «Ayer», «Esta semana» y «Antes»: icono con el color de su nivel,
  título y la hora relativa.
- No leído: punto índigo, título en negrita. Leído: título normal y texto secundario.
- Pasa a leído al tocarlo (abre su destino, como hoy) o al deslizar «Leído»; deslizar del todo lo descarta.
- Vacío: «Todo al día» con el texto de hoy («Lo que Yala te avise, suene o no, queda aquí 30 días.»).

## Riesgos y casos

- Cuatro chips con «De tu IA»: la fila ya pasa a scroll horizontal con más de dos (`filterChips`); medir en iPhone SE
  y con Dynamic Type grande.
- El badge del mini-hero y el número de la pestaña siguen contando solo borradores pendientes: no cambian.
- `Avisos24ListView` (la hoja «Ver los N») sobra; abrir la Bandeja desde la notificación de un aviso debe seleccionar
  el chip que le toca.
- Pruebas: `Avisos24UITests` (sección, «Ver los N», vacío, vencido) cambian de forma; añadir lógica pura para la
  clasificación por tipo.

## Hallazgo de las maquetas

Tres tipos se declaran pero ningún código los manda: `grupoTeToca`, `grupoSolicitud` y `grupoAprobado`. El aviso real
«Pia agregó 'sip' — te toca S/ 510.00» y «Te aprobaron» llegan sin tipo y el clasificador los guarda como
`grupoActividad` (gris, «Para tu registro»); la solicitud de unirse, también. Con el chip nuevo pesa más: son avisos
que piden algo y se ven como registro. Decidir en la construcción si se les pone su tipo al mandarlos
(`GroupNotificationService`).
