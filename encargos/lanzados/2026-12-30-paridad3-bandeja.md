Yala
# Bandeja: varios a la vez, deshacer, aprendizaje, avisos y textos en la web
---
card: YAL-877
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-bandeja, Yala/paridad2-grupos
toca: webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/bandejaMotor.ts, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/lecturas/bandeja.ts, webapp/src/client/i18n/areas/bandeja.ts, webapp/test/paridad3-bandeja/, tickets/backlog/2026-12-29-paridad-bandeja-varios-y-deshacer-1.md, tickets/done/2026-12-29-paridad-bandeja-varios-y-deshacer-1.md, tickets/backlog/2026-12-29-paridad-bandeja-varios-y-deshacer-2.md, tickets/done/2026-12-29-paridad-bandeja-varios-y-deshacer-2.md, tickets/backlog/2026-12-29-paridad-bandeja-aprender-y-avisos-1.md, tickets/done/2026-12-29-paridad-bandeja-aprender-y-avisos-1.md, tickets/backlog/2026-12-29-paridad-bandeja-aprender-y-avisos-2.md, tickets/done/2026-12-29-paridad-bandeja-aprender-y-avisos-2.md, tickets/backlog/2026-12-29-paridad-bandeja-textos.md, tickets/done/2026-12-29-paridad-bandeja-textos.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Completar pendientes de grupo y guardar transferencias desde la Bandeja web», «Repartir gastos de grupo de otras formas y confirmar pagos en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-bandeja-varios-y-deshacer-1.md` — **Bandeja: varios a la vez y deshacer (1 de 2)**. Eliges varios, deshaces un descarte y lo haces recurrente. (BAN-14, BAN-17)
   - `tickets/backlog/2026-12-29-paridad-bandeja-varios-y-deshacer-2.md` — **Bandeja: varios a la vez y deshacer (2 de 2)**. Eliges varios, deshaces un descarte y lo haces recurrente. (BAN-18, BAN-13, BAN-24, BAN-25)
   - `tickets/backlog/2026-12-29-paridad-bandeja-aprender-y-avisos-1.md` — **Bandeja: aprende y avisa (1 de 2)**. Aprende de cada comercio, enseña lo que viene y explica lo que sugirió la IA. (BAN-19, BAN-20)
   - `tickets/backlog/2026-12-29-paridad-bandeja-aprender-y-avisos-2.md` — **Bandeja: aprende y avisa (2 de 2)**. Aprende de cada comercio, enseña lo que viene y explica lo que sugirió la IA. (BAN-21, BAN-22, BAN-26, BAN-27, BAN-30)
   - `tickets/backlog/2026-12-29-paridad-bandeja-textos.md` — **Bandeja: los mismos nombres y el vacío**. Mismos nombres, mismo detalle y la invitación a conectar tu IA. (BAN-28, BAN-29, BAN-31, BAN-33)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-bandeja/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-877` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-877.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en modo semi: lo reversible va con la recomendación. Las cuatro de producto (BAN-20, 21, 28 y 33) se preguntaron al bot dueño a mediodía; sin respuesta, van con la recomendación.

**D1 · Tamaño** → Un solo PR con los 15 arreglos: comparten las mismas tres pantallas y el encargo pide un PR.

**D2 · Fecha (BAN-26)** → La regla del iPhone: sin fecha vale la de llegada y no cuenta como falta. Cualquier día pasado, nunca futuro.

**D3 · Más de 200 (BAN-24)** → El número es siempre el total real. La lista pide 200 y sigue de 200 en 200 al llegar al final, relee desde el
principio (las preguntas «¿es el mismo?» miran toda la lista) y en Archivados para en 500, como la app.

**D4 · Eliminar un pendiente (BAN-14)** → La nube solo elimina desde Archivados: la web descarta y elimina. Pide confirmar; descartar, no.

**D5 · Cambiar categoría a varios** → Solo a los del mismo lado (gasto o ingreso) que la categoría; los demás se quedan y se dice cuántos.

**D6 · Cuotas (BAN-17)** → Los mismos campos para la hoja de Cuotas (la de «Nuevo registro») y la Bandeja. Se eligen al guardar, como en la app; el
borrador no las guarda. Las que trajo el banco se quedan mientras no se cambien.

**D7 · Aprender (BAN-19)** → La cuenta se propone con la regla de la app: dos registros con ese nombre y los tres últimos en la misma cuenta. Al
guardar, si la memoria decía otra categoría, se corrige. Pide SQL; sin él, guardar funciona igual y solo se suma lo que ya sabía.

**D8 · Descartar (BAN-13, BAN-30)** → Al momento, tras guardar lo corregido, con «Deshacer». Si la nube no deja devolver, se sigue confirmando.

**D9 · Confianza (BAN-29)** → Solo lo que baja del 70 %. Lo que llegó sale al tocar el origen; el texto crudo del correo sigue sin salir de la nube.

**D10 · Últimos 4 dígitos (BAN-22)** → Los lee y los guarda el Worker desde el pendiente; la página nunca manda un número.
