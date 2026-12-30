Yala
# Pagos: detectar repetidos, calendario y los mismos nombres en Planificación
---
card: YAL-873
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-pagos-cuotas, Yala/paridad3-cuentas
toca: webapp/src/client/app/Pagos.tsx, webapp/src/worker/lecturas/pagos.ts, Yala/App/Services/ScheduledPaymentPaidStatusHelper.swift, webapp/src/client/app/PagosCalendario.tsx, webapp/src/worker/paid.ts, Yala/App/ViewModels/ScheduledPaymentsViewModel.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/Cuotas.tsx, webapp/src/client/i18n/areas/mascota.ts, webapp/src/client/i18n/areas/pagos.ts, webapp/src/client/i18n/es.ts, webapp/test/paridad3-pagos-calendario/, YalaTests/Paridad3PagosCalendario/, tickets/backlog/2026-12-29-paridad-pagos-detectar-y-calendario-1.md, tickets/done/2026-12-29-paridad-pagos-detectar-y-calendario-1.md, tickets/backlog/2026-12-29-paridad-pagos-detectar-y-calendario-2.md, tickets/done/2026-12-29-paridad-pagos-detectar-y-calendario-2.md, tickets/backlog/2026-12-29-paridad-planificacion-textos.md, tickets/done/2026-12-29-paridad-planificacion-textos.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Pagos: formulario, avisos, logo y grupo, y compras en cuotas en la web», «Cuentas y tarjetas: orden, formulario, detalle y varias monedas en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-pagos-detectar-y-calendario-1.md` — **Pagos: detectar repetidos y ver el calendario (1 de 2)**. Propone los pagos que se repiten, avisa si subieron y enseña cada día. (PAGO-33)
   - `tickets/backlog/2026-12-29-paridad-pagos-detectar-y-calendario-2.md` — **Pagos: detectar repetidos y ver el calendario (2 de 2)**. Propone los pagos que se repiten, avisa si subieron y enseña cada día. (PAGO-34, PAGO-37, PAGO-38, PAGO-39, PAGO-41, PAGO-47)
   - `tickets/backlog/2026-12-29-paridad-planificacion-textos.md` — **Planificación: los mismos nombres**. Pagos y Cuotas nombran y ordenan igual. (PAGO-51, PAGO-54, PAGO-55, PAGO-66, PAGO-67, PAGO-75)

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

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-pagos-calendario/` y las del iPhone en `YalaTests/Paridad3PagosCalendario/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-873` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-873.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Modo semi. Las cinco reglas de producto que los tickets dejan abiertas (37, 41, 47, 66 y 75) se preguntaron al bot dueño a las 11:18 y se le recordaron a las 11:38. **A las 12:41 no había respuesta.** Son reversibles, así que D6–D10 aplican la opción que recomendé: nadie las ha aprobado.

**D1 · ¿Dónde se detectan los pagos que se repiten?** → En el servidor de la web, con las mismas reglas del iPhone (`webapp/src/worker/lecturas/repetidos.ts`, con pruebas que las comparan), en una lectura aparte de la del mes.
Por qué: lee 200 días de registros y no debe retrasar el calendario. Alternativa descartada: en el navegador, que tendría que bajarse esos registros.

**D2 · ¿Dónde se guardan «Ahora no», «No es fijo», «Dejar así» y el interruptor?** → En este navegador y solo para esta cuenta, como en el iPhone, que los guarda en el teléfono.
Por qué: es la regla que ya tiene la app y no pide SQL. Alternativa descartada: guardarlos en la cuenta, que cambia también el iPhone y no lo pide el ticket.

**D3 · ¿Con qué catálogo se reconoce una suscripción?** → El corto de la app (`SubscriptionBrandCatalog`, 40 servicios), portado y comparado con el Swift por una prueba.
Por qué: el banco de logos tiene cientos de comercios y daría por suscripción un supermercado.

**D4 · ¿«Actualizar» y «Pausar» necesitan una escritura nueva?** → No: usan `/api/pagos/guardar`, que ya cambia el monto o pausa.

**D5 · Tamaño** → Un solo PR: son tres tickets de la misma pantalla.

**D6 · PAGO-37, ¿la web lleva la línea de tiempo del iPhone?** (asumido, sin respuesta) → No: su lista por fecha ya dice lo mismo.
Alternativa descartada: añadirla bajo el calendario, que repite los mismos pagos en la misma pantalla.

**D7 · PAGO-41, ¿qué pausados y terminados se ven?** (asumido, sin respuesta) → La regla del iPhone: un pausado sale en el mes en que cae, con su fecha; un terminado no sale.
Consecuencia: los terminados dejan de verse en Planificados de la web. Alternativa descartada: enseñarlos siempre en los dos.

**D8 · PAGO-47, ¿qué hace que una fecha esté pagada?** (asumido, sin respuesta) → Un registro enlazado, como en la web.
Consecuencia en el iPhone: si se borra el registro de un borrador aprobado, la fecha vuelve a deberse. Alternativa descartada: que el borrador aprobado siga contando, con un «pagado» que nada respalda.

**D9 · PAGO-66, ¿qué cifra manda en una compra en cuotas?** (asumido, sin respuesta) → Lo que queda, como en la app; la cuota va debajo con su número.

**D10 · PAGO-75, ¿qué topes tiene el formulario?** (asumido, sin respuesta) → Los de la web también en el iPhone: 3650 días atrás, 500 letras y TEA de 1000 %. Una compra guardada con fecha más antigua se puede seguir editando.
