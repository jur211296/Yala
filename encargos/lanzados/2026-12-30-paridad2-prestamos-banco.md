Yala
# Crear y administrar préstamos del banco en la web
---
card: YAL-856
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-cuotas
toca: webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/Pagos.tsx, webapp/src/worker/escrituraCuotas.ts, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/lecturas/pagos.ts, webapp/test/paridad2-prestamos-banco/, tickets/backlog/2026-12-29-paridad-prestamos-del-banco.md, tickets/done/2026-12-29-paridad-prestamos-del-banco.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas de Cuotas y Pagos que «Crear y cobrar ventas en cuotas desde la web». Arranca cuando esa sesión haya terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-prestamos-del-banco.md` — **Préstamos del banco en la web**. Crear, editar, terminar antes y eliminar un préstamo del banco. (PAGO-13, PAGO-14, PAGO-68)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-prestamos-banco/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-856` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-856.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Decisiones resueltas antes de escribir código (nocturno, sin nadie delante). Ninguna es vital.

1. **¿Hace falta SQL?** → Sí, `web9_15_paridad_prestamos`: `web_save_loan` y `web_finish_loan`. Guardar puede llevar el desembolso y terminar escribe el gasto, el préstamo y los pendientes de la Bandeja: van juntos o no va nada. Descartado: encadenar las funciones que ya hay; un corte a medias dejaría el gasto apuntado y el préstamo vivo.
2. **¿Eliminar?** → La función que ya existe (`web_delete_scheduled_payment`) y la misma regla que un pago planificado: los registros se quedan (decisión 6 de Jürgen). La web pregunta antes y dice cuántas cuotas iban pagadas. Descartado: ofrecer borrar también lo pagado, que el iPhone no ofrece.
3. **¿Qué pasa sin el SQL?** → Todo se lee igual y eliminar funciona. Guardar y terminar contestan `escritura_apagada`, sin dejar nada a medias.
4. **¿Dos pestañas terminando a la vez?** → La base recibe la próxima fecha que vio la web y rechaza (`conflicto`) si ya cambió: no se paga dos veces.
5. **Lo que se calcula** (cuota, próxima fecha, si queda activo, capital, interés que se ahorra) → en el servidor con `cuotasCalculo.ts`, portando `PrestamoBancoLogic.alGuardar` y `PrestamoTerminarLogic.plan`. El formulario usa el mismo módulo para el resumen vivo.
6. **¿Qué se puede editar?** → Lo del formulario del iPhone, salvo logo, etiquetas y nota, que se conservan. «Dejarlo como recurrente» no está en el ticket: no se añade.
7. **Aviso** → El que propone el asistente del iPhone al crear; al editar no se toca.
8. **¿Dónde se anota?** → En la misma hoja de Cuotas: «Compré», «Vendí» y «Préstamo».
9. **Planificados** → La fila lleva la etiqueta, la barra y «Cuota 9 de 24 · Debes S/ 6,200», y abre el préstamo en Cuotas, como en el iPhone abre su pantalla. El detalle de un préstamo o de una venta (por enlace directo) deja de ofrecer «Borrar» y «Editar» y lleva a Cuotas, donde sí se pregunta.
