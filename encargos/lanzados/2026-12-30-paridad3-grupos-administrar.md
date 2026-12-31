Yala
# Grupos: configurar, administrar, invitar, entrar e importar desde la web
---
card: YAL-878
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-bandeja, Yala/paridad2-grupos, Yala/paridad2-prestamos-personas, Yala/paridad2-yala-ia
toca: Yala/App/Views/Groups/GroupSettingsView.swift, gateway/src/web/groupsWriter.ts, webapp/src/client/app/GrupoEstadisticas.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/grupoEstadisticas.ts, Yala/App/Views/Groups/GroupMembersView.swift, webapp/src/client/app/Configurar.tsx, Web/src/pages/invite.astro, gateway/src/web/groupsReader.ts, webapp/test/paridad3-grupos-administrar/, YalaTests/Paridad3GruposAdministrar/, tickets/backlog/2026-12-29-paridad-grupos-configurar.md, tickets/done/2026-12-29-paridad-grupos-configurar.md, tickets/backlog/2026-12-29-paridad-grupos-administrar-1.md, tickets/done/2026-12-29-paridad-grupos-administrar-1.md, tickets/backlog/2026-12-29-paridad-grupos-administrar-2.md, tickets/done/2026-12-29-paridad-grupos-administrar-2.md, tickets/backlog/2026-12-29-paridad-grupos-entrar-e-importar-1.md, tickets/done/2026-12-29-paridad-grupos-entrar-e-importar-1.md, tickets/backlog/2026-12-29-paridad-grupos-entrar-e-importar-2.md, tickets/done/2026-12-29-paridad-grupos-entrar-e-importar-2.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Bandeja: varios a la vez, deshacer, aprendizaje, avisos y textos en la web», «Repartir gastos de grupo de otras formas y confirmar pagos en la web», «Apuntar préstamos con personas desde la web», «Pedir el permiso de Yala IA y apuntar desde el chat en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-grupos-configurar.md` — **Grupos: monedas, menos pagos y presupuesto**. Se configuran en la web y las estadísticas usan la moneda correcta. (GRU-11, GRU-12, GRU-13, GRU-40, GRU-34, GRU-43)
   - `tickets/backlog/2026-12-29-paridad-grupos-administrar-1.md` — **Grupos: eliminar, salir y administrar (1 de 2)**. Eliminar, ceder el grupo, nombrar administradores y avisar si quedan deudas. (GRU-14, GRU-15, GRU-16, GRU-17)
   - `tickets/backlog/2026-12-29-paridad-grupos-administrar-2.md` — **Grupos: eliminar, salir y administrar (2 de 2)**. Eliminar, ceder el grupo, nombrar administradores y avisar si quedan deudas. (GRU-18, GRU-22, GRU-63)
   - `tickets/backlog/2026-12-29-paridad-grupos-entrar-e-importar-1.md` — **Grupos: invitar, entrar e importar (1 de 2)**. Correo, entrar con una invitación e importar de Splitwise o Tricount. (GRU-19)
   - `tickets/backlog/2026-12-29-paridad-grupos-entrar-e-importar-2.md` — **Grupos: invitar, entrar e importar (2 de 2)**. Correo, entrar con una invitación e importar de Splitwise o Tricount. (GRU-39, GRU-21)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-grupos-administrar/` y las del iPhone en `YalaTests/Paridad3GruposAdministrar/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-878` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-878.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en sesión lanzada (semi): lo menor y reversible se da por bueno y se discute en el PR. La de producto (D1) se preguntó.

**D1 · ¿Quién puede invitar? (GRU-22)** → preguntado con `preguntar-bot` el 30-dic; recomendación A, cualquier administrador, en los dos lados.
Por qué: el ticket pide «decidir la regla» y nadie la tomó. Mientras llega la respuesta, la web sigue como está y el iPhone no se toca.

**D2 · ¿Se parte el encargo?** → sí: este PR trae el servidor completo y tres arreglos que ya se ven; las pantallas van en un encargo de continuación.
Por qué: la sesión pasó el tope de compactaciones de contexto (ADR-152 de casa) y seguir ampliándola la vuelve menos fiable. Alternativa descartada: un solo PR, que era la decisión inicial.

**D3 · ¿Quién recibe el grupo cuando se va el dueño? (GRU-15)** → la persona lo elige; viene marcada la que elegiría el iPhone (administrador primero, después el más antiguo).
Por qué: el ticket pide «la elección de nuevo dueño antes de salir». Alternativa descartada: que elija el servidor, sin opción.

**D4 · ¿Quién cambia «Menos pagos» y el reparto por defecto? (GRU-12)** → administradores; «una sola moneda» y la moneda, solo el dueño.
Por qué: el iPhone deja tocarlos a cualquier miembro, pero la base solo acepta el cambio de un administrador, así que ese es el permiso real. Alternativa descartada: abrir el permiso en la base, que es ampliar quién escribe sin que nadie lo pidiera.

**D5 · ¿Dónde esperan los saldos importados que faltan por emparejar? (GRU-19)** → en este navegador, por cuenta y grupo, y se borran al cerrar sesión; la hoja lo dice.
Por qué: en el iPhone también viven solo en el teléfono. Alternativa descartada: una tabla nueva en la nube, que cambia qué datos de terceros guardamos.

**D6 · ¿Qué acepta quien entra a un grupo desde la web? (GRU-39)** → los mismos cuatro puntos de Grupos del iPhone, y queda registrado en la cuenta con su versión.
Por qué: el iPhone no deja entrar sin aceptarlos. Alternativa descartada: entrar sin preguntarlo.

**D7 · ¿Qué enlace se reutiliza al invitar? (GRU-21)** → el más nuevo del grupo que siga sirviendo, con al menos un día y un uso por delante; si no hay, se crea otro.
Por qué: reutilizar uno que caduca en una hora deja a la otra persona fuera. Alternativa descartada: solo los creados por mí, que seguiría acumulando enlaces.

**D8 · ¿Qué pasa si el SQL no está aplicado?** → lo nuevo responde «desde la web todavía no se puede» y lo que ya existía sigue igual.
Por qué: el encargo pide que la web no se rompa. Alternativa descartada: ocultar las acciones con un permiso leído de la base, que añade una consulta a cada carga.
