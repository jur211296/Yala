Yala
# Panel: elegir la cifra grande, filtrar y tocar la distribución en la web
---
card: YAL-881
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-registros-lista, Yala/paridad3-cuentas, Yala/paridad3-estadisticas-reportes, Yala/paridad2-ajustes
toca: Yala/App/Logic/CifraGrande/CifraGrandeStore.swift, webapp/src/client/app/Divisas.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/panel/GraficaGasto.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/preferencias.ts, webapp/src/client/i18n/areas/panel.ts, webapp/src/worker/lecturas/preferencias.ts, webapp/src/worker/lecturas/tendencias.ts, Yala/App/Views/Settings/ExchangeRatesSheet.swift, webapp/src/client/app/Cuentas.tsx, webapp/test/paridad3-panel-cifra/, YalaTests/Paridad3PanelCifra/, tickets/backlog/2026-12-29-paridad-cifra-grande-y-tarjetas.md, tickets/done/2026-12-29-paridad-cifra-grande-y-tarjetas.md, tickets/backlog/2026-12-29-paridad-panel-filtros-y-distribucion.md, tickets/done/2026-12-29-paridad-panel-filtros-y-distribucion.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Registros: la lista y el calendario iguales en la web», «Cuentas y tarjetas: orden, formulario, detalle y varias monedas en la web», «Estadísticas y Reportes: filtros de la Comparativa y detalles en la web», «Cambiar la moneda y administrar la cuenta desde la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

### Ajuste del 29-dic-2026, 19:50 (hora de Lima): tocar gráficas queda pendiente

Jürgen todavía no eligió cómo se exploran los gastos tocando las gráficas. El comportamiento al tocar una gráfica, entre **resaltar, filtrar y bajar de nivel**, **NO se implementa ni se cambia en este encargo**, ni en la web ni en el iPhone: queda para la implementación de la propuesta que Jürgen elija entre A, B y D. Esto incluye las filas y leyendas equivalentes de esas gráficas en Panel, Distribución y Estadísticas. Conserva lo que existe hoy.

**Este encargo hace todo lo demás.** Este ajuste manda sobre cualquier indicación distinta de los tickets de este encargo.

- PANEL-22 queda aplazado: no añadas el menú «Ver solo / Ocultar» ni otro filtro al tocar una porción o una fila de la distribución.
- PANEL-21: sí puedes añadir la hoja de filtros del Panel y llevar los filtros a otras pantallas; no añadas el filtro al tocar una fecha en la gráfica.
- PANEL-23: sí puedes añadir la torta, el total y la variación; no le des un comportamiento nuevo al tocarla.
- PANEL-18: sí puedes mostrar la tasa del día; no añadas que tocar una moneda la aísle en la gráfica.
- PANEL-26 y PANEL-52 siguen: el menú de una tarjeta de cuenta («Filtrar por esta cuenta» y «Editar») y el enlace de la cifra grande a Estadísticas no son toques sobre gráficas.

Los puntos aplazados por este ajuste no requieren preguntar ni frenan la entrega, y no se les escriben pruebas que fijen un comportamiento nuevo. Anota en la resolución de tu ticket, en el PR y en el resumen de cierre qué partes quedaron aplazadas para la implementación de la propuesta elegida; el resto de los criterios de cierre sigue igual.


1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-cifra-grande-y-tarjetas.md` — **Panel: elige tu cifra grande**. La cifra que eliges en el iPhone manda también en la web, con sus ayudas. (PANEL-14, PANEL-16, PANEL-19, PANEL-18, PANEL-37, PANEL-52)
   - `tickets/backlog/2026-12-29-paridad-panel-filtros-y-distribucion.md` — **Panel: filtrar y tocar**. Más filtros, tocar una categoría y ver la torta. (PANEL-21, PANEL-22, PANEL-23, PANEL-26, PANEL-51)

   Antes de editar, comprueba en el código actual si algún arreglo ya quedó hecho por la primera o la segunda ola u otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden a tus arreglos y no contradigas ninguna:

   1. La web pide permiso antes de usar Yala IA, con el mismo permiso guardado en la cuenta.
   2. Los límites del plan gratis (cuentas y presupuestos) son iguales en la web que en el iPhone.
   3. La prueba gratis sigue una sola regla, contada en la cuenta y no en cada aparato: la de la web.
   4. La Comparativa corta en hoy en todas partes.
   5. Las devoluciones restan en los gráficos por categoría, en los dos lados.
   6. Eliminar un pago planificado no borra sus registros.
   7. En la conciliación viene elegido el monto del banco, en los dos lados.
   8. «Tu gasto del mes» cuenta hasta hoy.
   9. El ojo tapa todos los montos.
   10. Con «Solo gastos», la tarjeta de saldo se oculta en los dos lados.
   11. ⌘K abre la búsqueda en los dos lados.
   12. A la app pasan primero importar eligiendo columnas y el gasto por comercio.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_12` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos, y que no lo use otra sesión de estas olas. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.
   - El 29-dic se entregaron maquetas para explorar los gastos tocando la Distribución. Son propuestas que Jürgen todavía no votó: no las implementes. Si un arreglo de tus tickets cambia ese comportamiento, aplica el ajuste de arriba y deja anotado en el PR qué quedó aplazado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-panel-cifra/` y las del iPhone en `YalaTests/Paridad3PanelCifra/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-881` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-881.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Árbol medido: `origin/2.4` (`22dac93f7`) más el PR #1822, que trae dentro el #1821 y el #1804. Son la dependencia declarada, siguen en cola
y traen la hoja de filtros y «el filtro te sigue» que pide PANEL-21; montarse encima evita rehacerlos.

Ya hecho por otras olas, solo se comprueba: el diseño de la tarjeta (PANEL-26, CTA-35), las tarjetas de Tendencias y Planificación en
«Configurar Panel» (PANEL-19) y llevar los filtros a otra pantalla (PANEL-21, REG-23).

| Decisión | Elegido | Motivo |
|---|---|---|
| Dónde manda la cifra en la web | Panel, primera cifra del Resumen de Estadísticas y cifras de Registros | Es lo que dice la app: «Es la que ves en grande en el Panel, Estadísticas y Registros» |
| Cómo viaja | La clave que ya usa el teléfono, `cifraGrande.elegida`, pasa a `PrefSyncKey` y sube una vez | Molde de `TagOrderUpload` |
| Cómo la guarda la web | Función SQL propia (`web9_29`), aparte de `web_pref_keys()` | El orden entre migraciones da igual. Sin ella la web lee, y al cambiarla dice que aún no está disponible |
| Período terminado | «Tu saldo al cierre» en Estadísticas y Registros; en el Panel, siempre hoy | Como `CifraGrandeLogic.nombre` |
| Gráfica de Tendencias del Panel | La pieza de Estadísticas, con selector, variación, inicio y «Ver proyectado» | Una sola cuenta para las dos pantallas |
| Llevar la gráfica acumulada a la app | No | El ticket pide decidirlo; no hace falta para la paridad y es reversible |
| Tarjetas de Distribución | Cinco, como ya las pinta la web; cada una gobierna la torta y la lista del iPhone | Quitar «Etiquetas» en la web la quita en el teléfono |
| Filtro de moneda del Panel | El de verdad, por registro, no «las cuentas en esa moneda» | Estadísticas ya filtra así desde el #1821 |
| Ayudas | Los textos de la app, sin las frases que hablan de tocar la gráfica | Aquí no serían ciertas |
| Tabla de tasas | «Tus monedas» arriba en la app; la web queda igual | Lo que propone el ticket |

**Aplazado por el ajuste del 29-dic, 19:50** (espera la propuesta que elija Jürgen entre A, B y D): PANEL-22 entero; de PANEL-21, filtrar al
tocar una fecha; de PANEL-23, tocar la torta; de PANEL-18, aislar una moneda.
