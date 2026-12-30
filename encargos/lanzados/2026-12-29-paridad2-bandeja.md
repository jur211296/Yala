Yala
# Completar pendientes de grupo y guardar transferencias desde la Bandeja web
---
card: YAL-852
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/bandejaMotor.ts, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/lecturas/bandeja.ts, webapp/supabase/web9_09_paridad_bandeja_grupos.sql, webapp/supabase/web9_09_paridad_bandeja_grupos_rollback.sql, webapp/test/paridad2-bandeja/, tickets/backlog/2026-12-29-paridad-bandeja-transferencias-y-grupos-1.md, tickets/done/2026-12-29-paridad-bandeja-transferencias-y-grupos-1.md, tickets/backlog/2026-12-29-paridad-bandeja-transferencias-y-grupos-2.md, tickets/done/2026-12-29-paridad-bandeja-transferencias-y-grupos-2.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-bandeja-transferencias-y-grupos-1.md` — **Bandeja: transferencias, grupos y etiquetas (1 de 2)**. Un pendiente se guarda como transferencia o se lleva a un grupo, con sus etiquetas y su necesidad. (BAN-03)
   - `tickets/backlog/2026-12-29-paridad-bandeja-transferencias-y-grupos-2.md` — **Bandeja: transferencias, grupos y etiquetas (2 de 2)**. Un pendiente se guarda como transferencia o se lleva a un grupo, con sus etiquetas y su necesidad. (BAN-04, BAN-11, BAN-15, BAN-16)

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

   - Este trabajo lleva SQL. Prepáralo en `webapp/supabase/web9_09_paridad_bandeja_grupos.sql` y su marcha atrás en `webapp/supabase/web9_09_paridad_bandeja_grupos_rollback.sql`, con su prueba, siguiendo el formato de las migraciones anteriores. Antes de usar ese nombre, confirma que no exista en `origin/2.4` ni en los PR abiertos; si está ocupado, usa el siguiente libre desde `web9_07` en adelante. No modifiques `webapp/supabase/web6_01_escritura_personal.sql`: añade una migración nueva. **No apliques el SQL en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-bandeja/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-852` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-852.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: los cinco arreglos en uno.
Por qué: el encargo pide un solo PR y los cinco tocan el mismo detalle de la Bandeja. Alternativa descartada: partir BAN-03 en otro PR, porque BAN-11 usa la misma función de la base para llevar el gasto a la cuenta.

**D2 · Nombre del SQL** → `web9_11_paridad_bandeja_grupos.sql` (`web9_09` está en la base y `web9_10` lo usa el PR #1789).
Por qué: `web9_09` ya es de «paridad_registros» en 2.4. Alternativa descartada: reusar 09, que deja dos ficheros con el mismo número.

**D3 · ¿De dónde salen la descripción, el total y tu parte de un gasto de grupo?** → Del gateway (`WebGroupsReader`), al abrir el pendiente; la base comprueba lo que puede leer: que eres miembro activo, que el gasto sigue vivo, su moneda y lo que ya hay en tus registros.
Por qué: esas columnas están cifradas y la web no tiene la llave. Alternativa descartada: fiarse de lo que manda la página.

**D4 · «Lucía añade una cena y te tocan S/ 40»** → Lo mismo que el iPhone: si pagaste tú (o pediste registrarlo), eliges cuenta y categoría; si pagó Lucía, solo la categoría de tu parte, porque aún no salió dinero de ninguna cuenta tuya.
Por qué: el ticket cierra con «cada ejemplo da lo mismo en la app y en la web». Alternativa descartada: pedir cuenta siempre, que restaría S/ 40 de una cuenta de la que no salieron.

**D5 · El préstamo al grupo cuando pagaste tú** → La web crea el registro por el total en tu cuenta y, si el pendiente venía con el puente apagado, cambia en la misma transacción «tu parte» por «Préstamo a grupos».
Por qué: es lo que deja `bridgeVirtualOnly`; sin eso tu parte contaría dos veces hasta abrir el iPhone. Alternativa descartada: esperar al iPhone.

**D6 · Lo que se queda en el iPhone** → El aviso «tus líneas ya no suman tu parte» (Partir) y el gasto de grupo programado. Siguen con la nota de siempre y van a un ticket nuevo.
Por qué: el ticket nombra cuatro cosas (cuenta y categoría, pago, cambio de monto y enlazar) y estas dos no están; las líneas de «Partir» no existían en la web al empezar (llegaron esa noche con YAL-850). Alternativa descartada: resolverlas a medias.

**D7 · Transferencia: la otra parte** → Si la otra pierna también está pendiente (misma regla del iPhone: cuenta elegida, mismo día, signo contrario, mismo importe y única), se pregunta y con «Sí, es la misma» se guardan las dos juntas.
Por qué: el iPhone la ofrece y nunca la aplica sola. Alternativa descartada: juntarla sin preguntar.

**D8 · Transferencia y «Dejar para después»** → El tipo Transferencia no se guarda en el pendiente; solo al guardarlo del todo.
Por qué: la cuenta de enfrente vive en el teléfono (`BandejaTransferenciaMarca`), no en la nube. Alternativa descartada: marcarlo con la subcategoría de transferencia y perder la otra cuenta.

**D9 · Llevar un pendiente a un grupo** → «Compartido» en el detalle con tus grupos, tus personas y «Crear grupo»; abre el mismo formulario de gasto de Compartido ya relleno. Al guardarlo, si pagaste tú y el pendiente tenía cuenta en esa moneda, el registro queda en esa cuenta; si no, el iPhone preguntará la cuenta como siempre. Solo para los orígenes que el iPhone deja convertir.
Por qué: la persona ya dijo la cuenta; preguntarla otra vez es trabajo repetido. Alternativa descartada: solo borrar el pendiente.

**D10 · Necesidad** → Un solo selector (`SelectorNecesidad`, el que ya usa Editar registro) en el pendiente y en Nuevo registro, para gastos con categoría. «Dejar para después» no la guarda.
Por qué: el borrador no tiene esa columna, y el iPhone tampoco la conserva. Alternativa descartada: una columna nueva.

**D11 · Sin el SQL aplicado** → Los pendientes de grupo salen solo para leer, como hoy; Transferencia y «Compartido» no se ofrecen. Etiquetas y necesidad funcionan igual.
Por qué: el despliegue de la web y el del SQL no son a la vez. Alternativa descartada: enseñar botones que fallan.

**D12 · Detalles que salieron al construir** → (a) Un gasto o pago que ya está en tus cuentas no se registra otra vez: se quita el pendiente y se avisa. (b) Un pendiente de grupo no se descarta en la web, como hasta hoy. (c) Las cuentas que se ofrecen las decide el servidor: misma moneda, sin archivadas ni la de «Grupos»; tampoco se transfiere a esa. (d) «Compartido» ofrece las personas con las que ya tienes un grupo de dos; una nueva se añade en el iPhone. (e) Si el grupo no usa la moneda del pendiente, el monto se escribe a mano.
Por qué: son las reglas del iPhone o las que la web ya tenía. Alternativa descartada: relajarlas solo en la web.

**D13 · Revisor con contexto limpio antes del PR** → Se pasó, aunque la checklist del gate no aplica a `webapp/`, porque el cambio mueve dinero. Encontró ocho fallos; siete se arreglaron. Los dos graves: «Compartido» creaba el gasto sin mirar si el pendiente seguía ahí, y reintentarlo lo creaba dos veces.
Queda uno, menor: si un gasto de grupo cambió y el iPhone no ha pasado todavía, el préstamo que ya estaba en «Grupos» sigue con el importe viejo hasta que pase. Le ocurre igual a cualquier gasto de grupo editado, no solo desde la Bandeja.
