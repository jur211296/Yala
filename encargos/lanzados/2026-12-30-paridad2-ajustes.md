Yala
# Cambiar la moneda y administrar la cuenta desde la web
---
card: YAL-859
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Configurar.tsx, webapp/src/client/app/Divisas.tsx, webapp/src/client/app/preferencias.ts, webapp/src/worker/app.ts, webapp/src/worker/lecturas/preferencias.ts, webapp/src/worker/onboarding.ts, webapp/test/paridad2-ajustes/, tickets/backlog/2026-12-29-paridad-ajustes-moneda-y-cuenta.md, tickets/done/2026-12-29-paridad-ajustes-moneda-y-cuenta.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-ajustes-moneda-y-cuenta.md` — **Ajustes: moneda, vaciar datos y eliminar la cuenta**. Lo que hoy obliga a abrir el iPhone, con sus mismas confirmaciones. (AJU-06, AJU-05, AJU-22, AJU-31)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-ajustes/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-859` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-859.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Decisiones resueltas antes de escribir código (nocturno, sin nadie delante). Ninguna es vital: nada se aplica ni se despliega, y no se toca ningún dato real.

1. **¿Qué recalcula el iPhone si la moneda principal le llega cambiada desde la web?** → Medido en `CashFlowCalculator.resolvedAmount`, `BalanceHelper`, `BalanceTrendCalculator` y `shared-core`: un registro guardado con otra moneda principal se reconvierte desde su importe original con la tasa de su día, en la app y en la web. Basta con guardar la preferencia. Descartado: reescribir los registros desde la web, que no hace falta y sí puede fallar a medias.
2. **Moneda principal** → por `web_apply_pref`, que ya la admite. Con la hoja de confirmación del iPhone: saldo de hoy antes y después, y sus cuatro efectos. La nueva principal sale de las secundarias.
3. **Secundarias** → función nueva y aparte (`web_set_secondary_currencies`), sin redefinir `web_pref_keys`: el PR #1795 la redefine en `web9_15` y dos versiones se pisarían según el orden en que se apliquen.
4. **Eliminar cuenta** → el mismo orden que el iPhone (salir de los grupos y después borrar la cuenta), pero en una sola transacción (`web_delete_account`): o se hace entero o no se hace nada. Pasa por el gateway, que tiene la llave de los nombres de Grupos y limpia lo que no vive en Supabase (Pro, correo del banco, conector, cupo de IA). Descartado: llamarlo desde la web, que no debe tener esa llave.
5. **¿A quién se le ofrece eliminar la cuenta?** → A todos en Ajustes, también a quien usa solo Grupos. Dos confirmaciones, con los textos del iPhone. En el alta no se ofrece: quien apenas empieza vería «Eliminar mi cuenta» en la bienvenida.
6. **¿Y si un iPhone está llevando o trayendo los datos en ese momento?** → Se rechaza y se pide esperar: borrar la copia de la nube a mitad de una vuelta a iCloud perdería datos.
7. **Vaciar datos** → No entra. El ticket lo pone para después («vaciar datos, después») y hay un motivo: al vaciar, el iPhone vuelve a poner en lo personal los gastos de tus grupos; si el vaciado sale de la web, ningún aparato lo hace y esos registros se perderían. Pide un cambio en la app. Queda en su propio ticket, con lo medido.
8. **Solo grupos → Yala completo** → el alta que ya existe, a partir de la misma sesión. Si la cuenta ya se completó en otro aparato, entra directo. Antes de crear nada se puede volver a Grupos. Quien ya lleva sus finanzas en un iPhone con iCloud lee antes que no lo active aquí: medido en `CloudIdentityRoutingLogic`, con la cuenta ya completa el iPhone deja de ofrecer «Pasar a tu cuenta de Yala» y sus datos no podrían entrar en ella. El camino contrario no está en el arreglo del ticket: en el iPhone es solo una forma de ver la app.
9. **Cerrar las demás sesiones web** → una hoja de confirmación con los textos del iPhone. Cerrar una sola sigue siendo directo, como en el iPhone.
10. **¿Y sin el SQL aplicado o con el gateway anterior?** → Se puede leer todo. La moneda principal se cambia igual. Las secundarias y eliminar la cuenta dicen que todavía no están disponibles y no escriben nada.
