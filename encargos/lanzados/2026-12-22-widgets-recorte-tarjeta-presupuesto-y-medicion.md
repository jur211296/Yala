Yala
# Sale la tarjeta en vivo de presupuesto, queda la notificación, y se mide qué widgets hay puestos

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-689
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/Services/BudgetAlertService.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Presupuesto.swift, Yala/App/Logic/LiveActivities24/LiveActivities24PruebaUI.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift, YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift, YalaTests/LiveActivities24/LiveActivities24LogicaTests.swift, Yala/Services/Metrics/MetricsUse.swift, Yala/Services/Metrics/MetricsService.swift, panel/src/labels.ts, panel/src/view.ts, Yala/App/Logic/LiveActivities24/LiveActivities24Texto.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Logica.swift, Yala/Resources/*.lproj/LiveActivities24.strings, YalaWidgets/Resources/*.lproj/LiveActivities24.strings, YalaTests/WidgetsPuestosMedicion/, tickets/done/widgets-recorte-tarjeta-presupuesto-y-medicion.md
depende: Yala/widgets-recorte-prueba-iphone
---

## Contexto

Al pasarte de un presupuesto sale una tarjeta en vivo y a los minutos una notificación que dice lo mismo. Queda solo la notificación. Además hoy no sabemos qué widgets tiene puestos la gente, y hace falta para retirar del todo los ocultos.

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados se OCULTAN de la galería con `disfavoredLocations`; no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. Cruzar un umbral de presupuesto ya no abre tarjeta en vivo: sale solo la notificación de siempre, en el momento (hoy espera a la tarjeta), una vez por umbral y respetando sus ajustes y el silencio que ya existan.
2. Una tarjeta de presupuesto que siga viva al actualizar la app se cierra sola. Conserva lo mínimo que haga falta para eso y quita el resto, incluidos los textos que queden sin uso.
3. Medición: como mucho una vez al día por aparato, manda qué widgets hay puestos, por tipo y tamaño, con la telemetría propia (`MetricsService`), a partir de lo que ya lee `Tutorial24Estado.widgetsPuestos()` (`WidgetCenter`). Solo el tipo y el tamaño: ni montos, ni nombres, ni la configuración del widget. Respeta el ajuste de privacidad de la telemetría si existe. El servidor ya acepta nombres `[A-Za-z0-9_.-]{1,64}`.
4. Tiene que servir para los widgets viejos ocultos, los nuevos y los de la pantalla bloqueada sin volver a tocar esto, y distinguir «no tiene ninguno» de «no se midió».
5. Ponles nombre legible en `panel/src/labels.ts`. El despliegue del panel queda aparte: anótalo en la nota de cierre.
6. Pruebas de los dos cambios.

## Qué NO hay que tocar

- Las otras cuatro tarjetas en vivo (Apple Pay, correo del banco, pago planificado y voz) y su lógica.
- Los widgets de `YalaWidgets/Widgets/`. El gateway y sus tablas.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

Pasarse de un presupuesto da una sola notificación y ninguna tarjeta; las otras cuatro tarjetas siguen igual. La medición sale una vez al día con tipo y tamaño y nada más. Pruebas en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente en el código.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 por Device MCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas.
- Textos nuevos en todos los idiomas de la extensión, en español neutro latinoamericano para es-419.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción (gateway, panel, Supabase, CloudKit, APNs) ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

**D1 · ¿Se sale del `toca:` para quitar los textos sin uso?** → sí: los 32 `LiveActivities24.strings`, `LiveActivities24Texto.swift`, `LiveActivities24Logica.swift` y una línea de `panel/src/view.ts`.
Por qué: el encargo pide quitarlos y a la vez no los incluía. Lo autorizó Frank (el bot), no Jürgen. Alternativa descartada: dejar una card con la limpieza.

**D2 · ¿Qué se conserva de la tarjeta?** → su tipo y su dibujo en la extensión.
Por qué: sin el tipo la app no puede cerrar la que siga viva, y sin el dibujo se vería vacía hasta entonces. Alternativa descartada: borrar todo.

**D3 · ¿Y el aviso programado de esa tarjeta?** → se conserva.
Por qué: es la única notificación de ese umbral, que ya quedó marcado como avisado. Alternativa descartada: cancelarlo al cerrar la tarjeta.

**D4 · ¿Cómo viaja la medición?** → un evento `use` por widget distinto, `widgetPuesto.<tipo>.<tamaño>`, y `widgetPuesto.ninguno` si no hay.
Por qué: el panel cuenta por nombre y no lee el detalle, y con el tipo real del widget lo nuevo entra solo. Alternativa descartada: un evento con la lista en el detalle.

**D5 · ¿Y el ajuste de privacidad?** → no existe un interruptor de telemetría en Yala; se respetan los mismos frenos que el resto de eventos.

**D6 · ¿Identificador fijo para el aviso?** → sí, uno por presupuesto, período y umbral.
Por qué: con las notificaciones de iOS denegadas, el aviso se reintenta con cada gasto y dejaría una fila nueva en Bandeja › Avisos; antes la tarjeta lo tapaba. Lo encontró el revisor. Alternativa descartada: dejarlo como hallazgo.
