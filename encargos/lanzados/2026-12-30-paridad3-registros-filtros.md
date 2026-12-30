Yala
# Registros: los mismos filtros y una búsqueda por campo en la web
---
card: YAL-864
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-registros-acciones, Yala/paridad2-mi-mes
toca: Yala/App/Views/Records/RecordsFiltersView.swift, Yala/Services/FilterService.swift, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/RegistrosFiltros.tsx, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/preferencias.ts, webapp/src/worker/lecturas/registros.ts, Yala/App/Commands/YalaCommands.swift, Yala/App/Views/Transactions/NewTransactionView.swift, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/Shell.tsx, webapp/test/paridad3-registros-filtros/, YalaTests/Paridad3RegistrosFiltros/, tickets/backlog/2026-12-29-paridad-registros-filtros.md, tickets/done/2026-12-29-paridad-registros-filtros.md, tickets/backlog/2026-12-29-paridad-buscar.md, tickets/done/2026-12-29-paridad-buscar.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Duplicar, repetir y pasar registros a un grupo desde la web», «Llevar «Mi mes» a la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

### Ajuste del 29-dic-2026, 19:50 (hora de Lima): tocar gráficas queda pendiente

Jürgen todavía no eligió cómo se exploran los gastos tocando las gráficas. El comportamiento al tocar una gráfica, entre **resaltar, filtrar y bajar de nivel**, **NO se implementa ni se cambia en este encargo**, ni en la web ni en el iPhone: queda para la implementación de la propuesta que Jürgen elija entre A, B y D. Esto incluye las filas y leyendas equivalentes de esas gráficas en Panel, Distribución y Estadísticas. Conserva lo que existe hoy.

**Este encargo hace todo lo demás.** Este ajuste manda sobre cualquier indicación distinta de los tickets de este encargo.

- Sí puedes seguir con la hoja de filtros de Registros, el cálculo de REG-05 y, si corresponde, compartir filtros entre pantallas (REG-23). Al compartir filtros, no cambies qué pasa al tocar una gráfica.

Los puntos aplazados por este ajuste no requieren preguntar ni frenan la entrega, y no se les escriben pruebas que fijen un comportamiento nuevo. Anota en la resolución de tu ticket, en el PR y en el resumen de cierre qué partes quedaron aplazadas para la implementación de la propuesta elegida; el resto de los criterios de cierre sigue igual.


1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-registros-filtros.md` — **Registros: los mismos filtros**. Una categoría entera, transferencias y tildes filtran igual, y el filtro te sigue entre pantallas. (REG-05, REG-24, REG-23, REG-28, REG-29, REG-30)
   - `tickets/backlog/2026-12-29-paridad-buscar.md` — **Buscar: por campo y con acciones**. Eliges dónde buscar, editas desde el resultado y un presupuesto abre el suyo. (REG-38, REG-39, REG-40, REG-42, PANEL-42)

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

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_10` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos, y que no lo use otra sesión de estas olas. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.
   - El 29-dic se entregaron maquetas para explorar los gastos tocando la Distribución. Son propuestas que Jürgen todavía no votó: no las implementes. Si un arreglo de tus tickets cambia ese comportamiento, aplica el ajuste de arriba y deja anotado en el PR qué quedó aplazado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-registros-filtros/` y las del iPhone en `YalaTests/Paridad3RegistrosFiltros/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-864` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-864.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo semi): las recomendaciones se dan por buenas. Ninguna es vital. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí, uno solo, como pide el encargo. Por qué: son dos tickets sobre las mismas pantallas y partirlo obligaría a rebasar dos veces. Alternativa descartada: separar la búsqueda.

**D2 · ¿Hace falta SQL?** → No. Todo sale de condiciones que ya admite la lectura de registros. No hay nada que desplegar antes de la web.

**D3 · REG-05, ¿qué es «la categoría entera»?** → Todo lo suyo: lo visible, lo oculto y lo que no tiene subcategoría, como en la web. En la app, la hoja «Más filtros» guarda la categoría y no sus subcategorías, igual que los chips rápidos. Mezclada con otra a medias («Comida» entera + «Taxi»), la lista lleva también las ocultas de la entera, y un registro sin subcategoría pasa si están elegidas todas las de su categoría. Por qué: `FilterService` exige las dos listas a la vez y las gráficas dependen de eso, así que no se cambia. Alternativa descartada: unir las dos listas con «o», porque cambiaría qué pasa al tocar una gráfica (aplazado por Jürgen).

**D4 · REG-24** → «Gastos» e «Ingresos» (y «Solo gastos») dejan fuera transferencias, ajustes y saldos iniciales en la app. La regla va en `FilterService`, donde la leen todas las pantallas.

**D5 · REG-23, ¿se comparten los filtros en la web?** → Sí, el período y los filtros, en la pestaña del navegador, entre Panel, Registros y Estadísticas; Reportes comparte solo el período, porque su Comparativa no filtra. Lo compartido es lo que la persona ELIGE con el período, la hoja o los chips. Lo que abre una gráfica, un enlace o la búsqueda no se comparte: así tocar una gráfica hace lo mismo que hoy. Un filtro que una pantalla no tiene (la categoría en el Panel) no se aplica ahí y se conserva para las demás; dejar una pantalla sin filtros los quita todos. Alternativa descartada: compartir todo lo que se ve, porque un toque en una gráfica cambiaría el Panel.

**D6 · REG-29 y REG-30, ¿solo Registros?** → En las tres hojas de filtros de la web (Registros, Panel y Estadísticas), con la misma pieza. Por qué: son la misma hoja para quien la usa.

**D7 · REG-38, ¿«Todo» busca también en la necesidad?** → Sí, en la web y en la app. Hoy la app solo la mira con el chip «Necesidad»; el ejemplo del ticket tiene que dar lo mismo en los dos. Alternativa descartada: solo con el chip, que deja «esencial» sin resultados en «Todo».

**D8 · PANEL-42, ¿y Yala IA?** → ⌘K abre la búsqueda (decisión 11 de Jürgen). ⌘F sigue abriéndola en la app, y Yala IA pasa a ⇧⌘K. En la web, teclas sueltas como la N que ya existía: G gasto de grupo, I Yala IA, E editar el registro abierto, 1 a 9 secciones, «,» Ajustes, y ⌘Z o Ctrl+Z deshace un borrado mientras se ve su aviso. Por qué teclas sueltas: ⌘E, ⌘, y ⌘1 son del navegador.

**D9 · REG-40** → 10 registros agrupados por día y el mínimo de dos letras se queda, como propone el ticket.

**Aplazado por Jürgen (29-dic, 19:50):** qué pasa al tocar una gráfica, o las filas y leyendas equivalentes, en Panel, Distribución y Estadísticas. No se toca ni se le escriben pruebas.
