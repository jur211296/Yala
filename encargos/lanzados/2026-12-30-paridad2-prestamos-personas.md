Yala
# Apuntar préstamos con personas desde la web
---
card: YAL-857
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/Models/SplitSettlement.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, gateway/src/web/groupsWriter.ts, qa/cloud/prestamos_2_4_loan_columns.sql, shared-core/src/logic/groups.ts, webapp/src/client/app/Personas.tsx, webapp/src/worker/groupsWrite.ts, webapp/src/worker/lecturas/personas.ts, qa/cloud/prestamos_2_4_loan_columns.sql, qa/cloud/prestamos_2_4_rollback.sql, webapp/test/paridad2-prestamos-personas/, YalaTests/Paridad2PrestamosPersonas/, tickets/backlog/2026-12-29-paridad-prestamos-con-personas.md, tickets/done/2026-12-29-paridad-prestamos-con-personas.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-prestamos-con-personas.md` — **Préstamos con personas en la web**. Prestar no sale como gasto; se apunta, se abona una parte, se mueve la fecha y se recuerda. (EST-04, PAGO-15, PAGO-16)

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

   - El ticket indica que la marca de préstamo con personas vive solo en el teléfono y hay que subirla con `qa/cloud/prestamos_2_4_loan_columns.sql` (su marcha atrás es `qa/cloud/prestamos_2_4_rollback.sql`). Revisa ese SQL y complétalo solo si hace falta, con su rollback y su prueba. Si necesitas además SQL propio de la web, escríbelo en `webapp/supabase/` con un nombre libre desde `web9_07` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos. **No apliques ningún SQL en ningún entorno**: en la sección «Despliegue» del PR indica qué debe aplicar Dan, en staging y producción, antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-prestamos-personas/` y las de iOS en `YalaTests/Paridad2PrestamosPersonas/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-857` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-857.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Todo en un PR?** → Sí: canal de grupos, gateway, SQL, cálculo y pantallas.
Por qué: el encargo pide un solo PR y la marca no sirve si falta una de las piezas. Alternativa descartada: partirlo, que dejaría EST-04 a medias.

**D2 · ¿Cómo sube la marca desde el iPhone?** → `is_loan` y `loan_due_date` entran en la versión 6 del manifest de Grupos, como `recorded_at` en la 5. `loanRemindMe` no viaja.
Por qué: es lo que `prestamos_2_4_loan_columns.sql` ya preveía; si uno enciende su recordatorio no es asunto de la otra persona.

**D3 · Los préstamos apuntados antes de la versión 6** → Al subir de versión, el teléfono los vuelve a mandar con su marca antes de bajar de nuevo sus grupos.
Por qué: el servidor los tiene como pagos normales (`is_loan = false`) y, sin esto, la bajada les quitaría la marca en el propio teléfono.

**D4 · ¿Qué se aparta de gastos e ingresos en la web?** → Lo mismo que `PrestamosEnEstadisticas`: el préstamo, el abono que lo devuelve entero y el registro aprobado desde la Bandeja. Si Grupos no contesta, se aparta todo registro de un pago de grupo, como la app sin memoria.
Por qué: es la regla del iPhone. Los importes van cifrados, así que el Worker los pide al gateway, y solo si hay algún pago de grupo.

**D5 · «Le presté» con cuenta** → Dos pasos, como en YAL-853: primero el pago en el grupo, por el gateway; después el registro en tu cuenta, por la base. La cuenta es opcional. Si el segundo paso no se puede, el préstamo queda y el aviso lo dice.
Por qué: lo del grupo va cifrado y solo lo escribe el gateway.

**D6 · ¿Se reusa `web_group_settlement_account` (web9_13)?** → No: solo admite lo que pagas tú. `web9_16` trae la suya, con los dos sentidos («Me prestó» y «me devolvieron» entran a tu cuenta).

**D7 · El SQL de la marca** → No se toca: `prestamos_2_4_loan_columns.sql` está aplicado en staging y producción desde el 11-dic (`docs/RUNBOOK-staging-ddl.md`). Se prueba con su marcha atrás en `sql/correr.sh`.

**D8 · El aviso del día acordado** → La web no lo programa: la hoja dice que se enciende en el iPhone, como en las ventas en cuotas (YAL-855).
Por qué: el aviso es una notificación de cada teléfono. Alternativa descartada: encenderlo solo al llegar al iPhone, que avisaría también a quien lo apagó en otro teléfono.

**D9 · Recordarle** → Texto para compartir o copiar, en tercera persona y con lo abonado. Sin imagen.
Por qué: el ticket pide «texto para copiar o compartir».

**D10 · Quién puede qué** → Como la ficha del iPhone: la fecha y «Recordarle», solo quien prestó; el abono, cualquiera de los dos. En la app los botones son del préstamo más viejo. En la web cada préstamo abierto lleva su fecha y su «Recordarle», y el abono se ofrece en el más viejo de cada lado y moneda, que es el que lo recibe.

**D11 · ¿Y Yala IA del iPhone y el conector?** → Siguen contando el préstamo como gasto: usan el mismo cálculo, pero sin acceso a los grupos. Queda como ticket.
Por qué: el encargo es de la web, y dar los grupos al conector es una decisión de privacidad.
