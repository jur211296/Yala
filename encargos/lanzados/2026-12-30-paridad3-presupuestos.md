Yala
# Presupuestos: crear con alertas, otros meses, asistente y propuestas en la web
---
card: YAL-870
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-mi-mes, Yala/paridad2-prestamos-banco, Yala/paridad2-yala-ia
toca: webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/ajustes/CorreoYAlertas.tsx, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/client/app/Pagos.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/worker/lecturas/presupuestos.ts, webapp/src/client/app/panel/InsightsIA.tsx, webapp/src/worker/ia.ts, webapp/test/paridad3-presupuestos/, tickets/backlog/2026-12-29-paridad-presupuestos-crear-1.md, tickets/done/2026-12-29-paridad-presupuestos-crear-1.md, tickets/backlog/2026-12-29-paridad-presupuestos-crear-2.md, tickets/done/2026-12-29-paridad-presupuestos-crear-2.md, tickets/backlog/2026-12-29-paridad-presupuestos-lista-y-detalle.md, tickets/done/2026-12-29-paridad-presupuestos-lista-y-detalle.md, tickets/backlog/2026-12-29-paridad-presupuestos-asistente.md, tickets/done/2026-12-29-paridad-presupuestos-asistente.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Llevar «Mi mes» a la web», «Crear y administrar préstamos del banco en la web», «Pedir el permiso de Yala IA y apuntar desde el chat en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-presupuestos-crear-1.md` — **Presupuestos: crear con alertas (1 de 2)**. Un presupuesto creado en la web avisa, y explica qué cuenta. (PRE-07, PRE-08, PRE-24)
   - `tickets/backlog/2026-12-29-paridad-presupuestos-crear-2.md` — **Presupuestos: crear con alertas (2 de 2)**. Un presupuesto creado en la web avisa, y explica qué cuenta. (PRE-29, PRE-30, PRE-31, PRE-32, PRE-33, PRE-53)
   - `tickets/backlog/2026-12-29-paridad-presupuestos-lista-y-detalle.md` — **Presupuestos: otros meses y por categoría**. Ves otros períodos, eliges favoritos y abres por categoría. (PRE-09, PRE-10, PRE-12, PRE-19, PRE-35, PRE-36)
   - `tickets/backlog/2026-12-29-paridad-presupuestos-asistente.md` — **Presupuestos: asistente y propuestas**. Crear paso a paso y aplicar o descartar propuestas juntas. (PRE-11, PRE-16, PRE-18, PRE-22)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-presupuestos/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-870` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-870.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Medido el 30-dic-2026 sobre `origin/2.4` (`b13363493`) con el PR 1802 (Yala IA) fusionado en la rama. Ninguno de los 19 arreglos estaba hecho.

1. **Alertas al crear (PRE-07).** La web crea con 75 % y 100 %, como el asistente de la app, y deja elegir 50, 75, 90, 100 u otro al crear y al editar. El iPhone solo avisa si además está encendido «Alertas de presupuesto» en Notificaciones: la web lo enciende con el presupuesto. Esa clave no se puede escribir hoy desde la web ⇒ SQL `web9_22`. Sin él, el presupuesto se guarda igual y la web dice dónde encenderlo.
2. **Avisos inteligentes (PRE-08).** Se dice en Notificaciones que se cambian en el iPhone (alternativa que admite el ticket): viven en el almacén del teléfono. Se añade el interruptor de las alertas de presupuesto, que sí viaja.
3. **Palabras (PRE-29 a PRE-32).** Salen de los `.strings` de la app en los 16 idiomas, copiadas por un script, no traducidas otra vez.
4. **«¿Era de prueba?» (PRE-33).** Solo en la app: la bienvenida de la web no crea un presupuesto de prueba.
5. **Botón de crear (PRE-53).** El de Metas (índigo relleno) en Presupuestos y Pagos.
6. **Favoritos (PRE-09).** Estrella en el detalle y hoja «Presupuestos en el Panel» para marcar y ordenar. Se escriben `is_favorite` y `favorite_order` con la función que ya existe.
7. **Predicción (PRE-10).** El mismo cálculo del Flujo de caja de la web (`flujoPrediccion.ts`), con las reglas de la app: solo mensuales y solo el período en curso.
8. **Tipo y período (PRE-12, PRE-35).** El servidor calcula la lista de cualquier período con las funciones del detalle. Topes: 520 semanas, 120 meses, 20 años. Selector para saltar.
9. **Por categoría (PRE-19) y gráfica (PRE-36).** Grupo por categoría que se abre a subcategorías; el filtro vale en los dos niveles. El acumulado del día, con puntero, dedo o teclado.
10. **Asistente (PRE-11).** Guiado, con los pasos y los textos de la app, y «Usar formulario» conserva lo respondido.
11. **«Presupuestos para ti» (PRE-16).** Las cifras las calcula Yala sin IA: se enseñan al entrar sin gastar cupo ni pedir el permiso; la explicación con IA se sigue pidiendo aparte. Solo Pro, como la app.
12. **Mascota (PRE-18).** Desde el 90 %, una vez por período, con «Ajustar» y «Dejar así», en la lista (como la app) y también en el detalle.
13. **Moneda (PRE-22).** La principal, o la de la cuenta si se elige una sola. **Abierta:** si la app debe ofrecer el selector; se consulta, y mientras la app queda como está.
