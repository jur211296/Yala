---
id: 2026-11-27-finde-grupos-telemetria-y-pdf
status: done
priority: medium
area: "groups-backend-g2-sync-channel, groups-backend-g5-cutover, own-metrics, image-capture-ocr-vision"
created: 2026-11-27
updated: 2026-11-28
source: "lote 4 de 2.3 (encargo 2026-11-28-finde-grupos-telemetria-y-pdf), decisiones de Jürgen del 27-nov (t2025u, t2026u)"
---

# Lote 4 de 2.3: Crear grupo sin alta a medias, eco de Grupos sin doble recálculo, telemetría que no se pierde y PDF con techo

Cuatro cards del backlog de 2.3.

## 1. «Crear grupo» inserta antes de leer

**Seguía en 2.3.** `GroupBackendMembershipService.createGroup` insertaba el grupo y después leía al dueño: si esa lectura
fallaba tras el RPC, el grupo quedaba insertado sin guardar en el contexto compartido y el siguiente `save()` de cualquier
pantalla lo subía con el autor normal. Ahora las dos lecturas van antes del primer insert, como en `createPersonGroup`.
Prueba: `CrearGrupoLecturaFallidaTests` (seam `_testThrowOnMemberFetch`: contexto limpio y un `save()` ajeno no persiste
nada; control sin el seam; source-scan del orden).

## 2. El eco de Grupos recalculaba la app otra vez

**Medido, y pasaba.** Con el canal real (`drainOnce` → `pushPending` → `pullUntilExhausted`) contra un servidor falso que
devuelve lo subido como el gateway (`server_seq > since`, sin filtro de origen), el pull siguiente a guardar un gasto de grupo
traía su eco (gasto y repartos), avisaba a la app (`onRemoteChangesApplied` = `incrementDataVersion`) y volvía a puentear el
gasto. Con el aviso del formulario, dos recálculos por gasto guardado.

**Arreglo**, criterio del canal personal: el pull compara lo que baja con lo que ya hay (`GroupPageEchoTally` y los
`Group*EchoSnapshot`, con las fechas truncadas al milisegundo como el wire). El eco idéntico se aplica igual (el cursor
avanza), pero no avisa ni se vuelve a puentear si ya está puenteado (tiene su movimiento o borrador enlazado y no lleva
`bridgePending`): ahí volver a puentear borraría y recrearía sus transacciones sin que la app se enterara. Vuelve al puente
si un reparto suyo cambia en la misma página, si su puente quedó pendiente o si el puente no lo atendió nunca (lo cazó el
revisor del gate: el eco era lo que curaba en la misma sesión un puente local fallido o sin contexto). La meta del grupo,
los miembros y un cambio de dueño (`owned_groups`) cuentan siempre como cambio. Prueba: `EcoDeGruposTests` (eco, cambios de otro
aparato, página mixta, reparto cambiado, eco sin puente o con el puente fallido, y precisión de fechas). Mutante medido: con el aviso de antes
(«hubo deltas») el eco da 1 aviso extra y se vuelve a puentear.

## 3. Telemetría que se apuntaba como enviada y no llegaba

**Causa medida: el muestreo de Analytics Engine, no un lote rechazado.** El gateway escribía `indexes: [install]`, y el
índice es la clave de muestreo de AE: en una ráfaga de una misma instalación AE guarda una fila con `_sample_interval = 2` y
descarta la otra. La instalación del 13-nov lo muestra: `alta.paso.confirmation`, `register` y `alta.termina` llevan peso 2,
y son los que representan a los tres «perdidos» (`alta.paso.purpose`, `panel`, `primeros.pasos.ve`). En staging, el mismo
lote de 6 eventos: con el índice por instalación AE guardó 3 (peso 2); con el índice por evento, 6 de 6 (peso 1). Un alta
completa en el simulador contra staging no tuvo ningún evento inválido ni ningún 400.

**Arreglo:**
- Gateway (`gateway/src/metrics.ts`): `indexes: [install|e|n]` (`samplingIndex`), y un lote con algún evento inválido
  escribe los válidos y rechaza solo el malo (200 con `rejected`, log `[metrics] evento rechazado`); un lote sin ningún
  válido sigue siendo 400. Pruebas: `gateway/test/finde23-metrics.test.ts` y las goldens de `metrics.test.ts`.
- Cliente: `MetricsEventSanitizer` deja cada evento en la forma que el gateway acepta antes de enviar (detalle vacío o largo,
  nombre fuera del patrón, `x` no finito, que además tumbaba el lote en el `JSONEncoder`). Prueba:
  `TelemetriaLoteConEventoMaloTests`.
- **Desplegado** en staging (3855350a) y producción (0cd94b89; vuelta atrás: bcce08e0), sobre la base que ya corría allí
  (537c9b20b + correo y push de a071a00b2e) y sin los cambios de Compartido que 2.3 tiene y no se han desplegado.
  Producción verificada con un lote de prueba (instalación `00000000000000c1`, `app = lote4-prueba`): 3 válidos con peso 1 y
  el malo rechazado solo.

**Cuánto pesaba en producción:** los 7 días anteriores al despliegue, 71 filas de `yala_metrics` llevan
`_sample_interval = 2` frente a 756 con 1: unos 71 eventos descartados de ~898 (≈8 %). Para comprobar con tráfico real
que ya no pasa (el sábado del despliegue no hubo tráfico real en la media hora vigilada):

```sql
SELECT _sample_interval, count() AS filas FROM yala_metrics
WHERE timestamp > toDateTime('2026-11-28 22:58:00') AND blob4 != 'lote4-prueba' GROUP BY _sample_interval
```

Con el arreglo, todo en `_sample_interval = 1` salvo ráfagas de un mismo evento.

**Lo que no se recupera:** las filas que AE ya muestreó (antes de hoy) no vuelven; los totales con `sum(_sample_interval)`
siguen cuadrando, pero un embudo por evento e instalación de antes de hoy tiene huecos.

## 4. PDF sin techo de píxeles

Hecho en su ticket: `tickets/done/pdf-pages-render-without-a-pixel-ceiling.md` (mediaBox medido 8064 × 6048 pt; techo al
lado mayor de entrada de fotos).

## Pruebas

Unit: las cuatro suites de `YalaTests/Finde23GruposYMonitoreo/` más las vecinas de Grupos, métricas y PDF. Gateway: suite
completa en verde.
