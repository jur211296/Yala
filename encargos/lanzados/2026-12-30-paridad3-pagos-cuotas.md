Yala
# Pagos: formulario, avisos, logo y grupo, y compras en cuotas en la web
---
card: YAL-872
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-presupuestos, Yala/paridad2-prestamos-banco, Yala/paridad2-registros-acciones
toca: webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/Pagos.tsx, webapp/src/client/i18n/areas/pagos.ts, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/lecturas/pagos.ts, webapp/src/client/app/PagosCalendario.tsx, webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/i18n/areas/cuotas.ts, webapp/src/worker/escrituraCuotas.ts, webapp/test/paridad3-pagos-cuotas/, tickets/backlog/2026-12-29-paridad-pagos-formulario.md, tickets/done/2026-12-29-paridad-pagos-formulario.md, tickets/backlog/2026-12-29-paridad-pagos-avisos-logo-y-grupo.md, tickets/done/2026-12-29-paridad-pagos-avisos-logo-y-grupo.md, tickets/backlog/2026-12-29-paridad-cuotas-compras-1.md, tickets/done/2026-12-29-paridad-cuotas-compras-1.md, tickets/backlog/2026-12-29-paridad-cuotas-compras-2.md, tickets/done/2026-12-29-paridad-cuotas-compras-2.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Presupuestos: crear con alertas, otros meses, asistente y propuestas en la web», «Crear y administrar préstamos del banco en la web», «Duplicar, repetir y pasar registros a un grupo desde la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-pagos-formulario.md` — **Pagos: suscripción, monto estimado y etiquetas**. Los campos del formulario que faltan en la web. (PAGO-19, PAGO-20, PAGO-23, PAGO-27, PAGO-28, PAGO-30, PAGO-52)
   - `tickets/backlog/2026-12-29-paridad-pagos-avisos-logo-y-grupo.md` — **Pagos: avisos, logo y compartido**. Eliges cuándo te avisa, sale el logo y se comparte con un grupo. (PAGO-21, PAGO-22, PAGO-24, PAGO-25, PAGO-26)
   - `tickets/backlog/2026-12-29-paridad-cuotas-compras-1.md` — **Compras en cuotas: pasar un gasto y afinar el interés (1 de 2)**. Un gasto ya guardado pasa a cuotas y el interés sale de la cuota del banco. (PAGO-58, PAGO-59, PAGO-63)
   - `tickets/backlog/2026-12-29-paridad-cuotas-compras-2.md` — **Compras en cuotas: pasar un gasto y afinar el interés (2 de 2)**. Un gasto ya guardado pasa a cuotas y el interés sale de la cuota del banco. (PAGO-65, PAGO-60, PAGO-61, PAGO-62)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-pagos-cuotas/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-872` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-872.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

**Corte (30-dic, 10:00).** La sesión pasó el tope de compactaciones (ADR-152): entran los puntos 1 a 6, 9 y 10. Las cuotas (7 y 8, PAGO-58 a 63 y 65) van en un encargo de continuación.

Medido en `a56b80bb9`: los 19 arreglos siguen sin hacer en la web; ninguna ola anterior los trae.

1. **Dónde se cambia.** Solo la web. PAGO-30 iguala la web a la app, sin tocar iOS.
2. **Topes (PAGO-30).** Cada 1–30 días, 12 semanas, 12 meses, 5 años. El nombre y la nota dejan de cortarse en el formulario; la base limita el nombre a 120 y el SQL nuevo lo amplía. Sin ese SQL, un nombre más largo sale como error del campo, no como fallo general.
3. **Moneda (PAGO-27).** La de la cuenta, sin selector. Un pago nacido de un registro conserva la del registro mientras la cuenta siga siendo la suya.
4. **Avisos (PAGO-21/22).** Los dos del iPhone. Uno nuevo nace con «el día» y «3 días antes».
5. **Logo (PAGO-25).** El build de la web publica los logos de la app sin copiarlos al repo, con el mismo casado por nombre. La foto propia va al bucket que ya usa el iPhone (`scheduled-payment-logos`), por una ruta del Worker; falta el permiso de subir, que va en el SQL nuevo.
6. **Compartido (PAGO-24).** Crear, editar, borrar y la etiqueta «Compartido» en la web, con SQL nuevo. Quién crea el gasto en el grupo al vencer se consultó al bot el 30-dic a las 09:46: recomendada, también la web.
7. **Interés (PAGO-63).** Se concilia en el servidor tras guardar, editar, adelantar o quitar, con la misma marca que el iPhone (`cuotaInteres:<ms>:<k>`), para que ninguno duplique al otro.
8. **Saldo inicial en cuotas (PAGO-65).** Una función SQL atómica, con las mismas marcas `meta_ref` que el iPhone.
9. **Sin el SQL aplicado** la web sigue: lo nuevo que depende de él contesta «escritura apagada» y lo demás funciona.
10. **Asistente (PAGO-26).** Solo la frase resumen, que es el mínimo que pide el ticket.
