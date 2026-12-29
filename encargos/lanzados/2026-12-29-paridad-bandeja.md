Yala
# Guardar pendientes de la Bandeja web sin fallos ni duplicados
---
card: YAL-821
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/bandejaMotor.ts, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/lecturas/bandeja.ts, webapp/supabase/web9_01_paridad_bandeja.sql, webapp/supabase/web9_01_paridad_bandeja_rollback.sql, webapp/test/paridad-bandeja/, tickets/backlog/2026-12-29-paridad-bandeja-guardar-sin-fallos-1.md, tickets/done/2026-12-29-paridad-bandeja-guardar-sin-fallos-1.md, tickets/backlog/2026-12-29-paridad-bandeja-guardar-sin-fallos-2.md, tickets/done/2026-12-29-paridad-bandeja-guardar-sin-fallos-2.md
---

## Contexto

Escrito el 2026-12-29 10:44 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-bandeja-guardar-sin-fallos-1.md` — **Bandeja: guardar no falla ni duplica (1 de 2)**. Los pendientes de un pago planificado se guardan, y la web avisa si un gasto ya está antes de guardarlo dos veces. (BAN-01, BAN-02, BAN-05)
   - `tickets/backlog/2026-12-29-paridad-bandeja-guardar-sin-fallos-2.md` — **Bandeja: guardar no falla ni duplica (2 de 2)**. Los pendientes de un pago planificado se guardan, y la web avisa si un gasto ya está antes de guardarlo dos veces. (BAN-09, BAN-10, BAN-12)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - La web pide permiso antes de usar Yala IA, con el mismo permiso guardado en la cuenta.
   - La prueba gratis sigue una sola regla, contada en la cuenta y no en cada aparato: la de la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Prepara el SQL en `webapp/supabase/web9_01_paridad_bandeja.sql` y su marcha atrás en `webapp/supabase/web9_01_paridad_bandeja_rollback.sql`, siguiendo el formato de las migraciones anteriores. **No apliques el SQL en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-bandeja/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-821` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de olas posteriores, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` está en auto-merge.

## Cierre

Deja el PR con auto-merge y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se mergeó, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Medido antes de tocar nada: ninguno de los seis arreglos estaba hecho. Ninguna decisión era vital; todas siguen lo que ya hace el iPhone.

1. **Tamaño.** Los dos tickets comparten la misma pieza de la base (leer de qué pago sale un pendiente y con qué se unió) y salen juntos en este PR.
2. **Qué funciones escriben.** Los pendientes sueltos siguen por `web6_01`, sin cambios. Los que salen de un pago o están unidos van por las siete funciones nuevas de `web9_01`, que escriben registro, pendiente y pago en una sola transacción.
3. **Sin el SQL aplicado.** Los pendientes de pago y los unidos se ven solo para leer y no entran en «Guardar los completos». No salen preguntas ni acciones en Archivados. Lo demás funciona igual.
4. **Duplicados.** Los comprueba el servidor al guardar, con los datos corregidos, y responde sin guardar. La página pregunta y solo entonces guarda igual. En el lote se quedan fuera y el aviso dice cuántos.
5. **Apple Pay y correo del banco.** Se comparan con los registros que no salieron de esa misma fuente, como en el iPhone.
6. **«Son distintos» y «No es ese pago»** se recuerdan en el navegador, como la app los recuerda en cada teléfono. Si cambia el importe, se vuelve a preguntar.
7. **Pagos de grupo.** Fuera de «¿Es tu pago?»: se completan desde el grupo en el iPhone, como ya hacía la web.
8. **Archivados.** En la fila se abre el detalle; ahí y en la selección de varios están «Volver a pendientes» y «Eliminar para siempre». Un pendiente de grupo que el iPhone no deja tocar tampoco se toca aquí.
9. **Texto crudo de un aviso.** Ninguna lectura de la web lo devuelve; al unir y separar lo mueve la base.
10. **Referencias de diseño.** Mobbin pidió iniciar sesión. Se usaron las tarjetas de la Bandeja del iPhone y el sistema de diseño de la web.
