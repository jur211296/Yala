Yala
# Marcar pagos como pagados y usar el dinero de las metas en la web
---
card: YAL-851
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Metas.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/Pagos.tsx, webapp/src/client/i18n/areas/pagos.ts, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/lecturas/pagos.ts, webapp/src/worker/rutasEscritura.ts, webapp/test/paridad2-pagos-metas/, tickets/backlog/2026-12-29-paridad-pagos-pagado-y-saltar-1.md, tickets/done/2026-12-29-paridad-pagos-pagado-y-saltar-1.md, tickets/backlog/2026-12-29-paridad-pagos-pagado-y-saltar-2.md, tickets/done/2026-12-29-paridad-pagos-pagado-y-saltar-2.md, tickets/backlog/2026-12-29-paridad-metas-usar-y-empezar.md, tickets/done/2026-12-29-paridad-metas-usar-y-empezar.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-pagos-pagado-y-saltar-1.md` — **Pagos: marcar pagado y saltar una fecha (1 de 2)**. Marcas un pago como pagado, saltas un mes y lo puedes deshacer desde la web. (PAGO-04, PAGO-05)
   - `tickets/backlog/2026-12-29-paridad-pagos-pagado-y-saltar-2.md` — **Pagos: marcar pagado y saltar una fecha (2 de 2)**. Marcas un pago como pagado, saltas un mes y lo puedes deshacer desde la web. (PAGO-06, PAGO-53, PAGO-32, PAGO-45, PAGO-46)
   - `tickets/backlog/2026-12-29-paridad-metas-usar-y-empezar.md` — **Metas: usar el dinero y empezar con lo que ya tienes**. Pagas algo con una meta, dices de cuál salió y la creas con lo ya ahorrado. (PRE-39, PRE-40, PRE-41, PRE-43, PRE-42)

   Antes de editar, comprueba en el código actual si algún arreglo ya quedó hecho por la primera ola u otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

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

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_07` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-pagos-metas/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-851` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-851.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí. Son doce arreglos de tres tickets que comparten pantallas y textos.
Por qué: el encargo pide un solo PR. Alternativa descartada: partirlo en pagos y metas; las dos mitades tocan el mismo fichero de escritura.

**D2 · ¿Cómo se guarda «Ya lo pagué» sin SQL nuevo?** → Con pendiente en la Bandeja, se aprueba por el camino que ya existe (una transacción). Sin él, se crea el registro enlazado y se mueve el pago; si lo segundo falla, el registro se retira.
Por qué: funciona aunque Dan no haya aplicado nada. Alternativa descartada: una función SQL para todo, que dejaría el botón muerto hasta el despliegue.

**D3 · ¿Qué SQL hace falta?** → Uno solo, `web9_12`: crear en la Bandeja el pendiente de un pago (PAGO-53 y al deshacer un salto). Sin él aplicado, el pago se guarda igual y el pendiente lo crea el iPhone, como hoy.
Por qué: ninguna función de la nube crea un borrador; las que hay solo editan.

**D4 · Al deshacer un salto, ¿vuelve el pendiente descartado o se crea otro?** → Se crea otro, como el iPhone (`recreateDraftIfNeeded`).

**D5 · ¿Qué pagos se marcan y se saltan desde la web?** → Todos menos los de Grupos y las ventas a una persona de un grupo, que la base no deja mover. Los préstamos y las ventas en cuotas sí: en el iPhone siguen la misma regla de fechas.

**D6 · ¿Qué registros se ofrecen en «Ya lo apunté»?** → Los del iPhone (±15 días, mismo tipo, sin transferencias ni ajustes ni ya enlazados), menos los de un grupo, que la base no deja enlazar desde la web.

**D7 · Sin cuenta o sin categoría, ¿qué hace «Apuntarlo ahora»?** → La misma hoja las pide. El iPhone abre el formulario de la Bandeja; aquí es un paso menos y pide lo mismo.

**D8 · Una fecha ya saltada que sigue siendo la próxima** → Antes de apuntar o enlazar, la web la pasa de largo, como hace el iPhone al abrirse.
Por qué: quien solo usa la web no tiene ese arranque, y el pago siguiente se quedaría una fecha atrás.

**D9 · Registrar un interés son varias escrituras (el ingreso y una por meta)** → En orden, y si una falla se deshacen las anteriores.

**D10 · La firma de IA en commits y PR** → No va: lo prohíben el encargo, el `CLAUDE.md` global y el del repo.
