Yala
# Repartir gastos de grupo de otras formas y confirmar pagos en la web
---
card: YAL-853
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: gateway/src/web/groupsWriter.ts, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/groups.ts, webapp/src/worker/groupsWrite.ts, webapp/test/paridad2-grupos/, tickets/backlog/2026-12-29-paridad-grupos-repartir-de-otras-formas.md, tickets/done/2026-12-29-paridad-grupos-repartir-de-otras-formas.md, tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-1.md, tickets/done/2026-12-29-paridad-grupos-confirmar-pagos-1.md, tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-2.md, tickets/done/2026-12-29-paridad-grupos-confirmar-pagos-2.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-grupos-repartir-de-otras-formas.md` — **Grupos: repartir por monto, porcentaje o partes**. El gasto se reparte como en el iPhone, con categoría y en otra moneda. (GRU-05, GRU-07, GRU-09, GRU-25, GRU-58)
   - `tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-1.md` — **Grupos: confirmar pagos y ver dónde quedó (1 de 2)**. Quien recibe un pago lo confirma en la web, y lo apuntado llega a tus cuentas sin abrir el iPhone. (GRU-06)
   - `tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-2.md` — **Grupos: confirmar pagos y ver dónde quedó (2 de 2)**. Quien recibe un pago lo confirma en la web, y lo apuntado llega a tus cuentas sin abrir el iPhone. (GRU-08, GRU-35, GRU-59, GRU-61, GRU-26)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-grupos/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-853` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-853.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Todo en un PR?** → Sí, los once arreglos.
Por qué: el encargo pide un solo PR y comparten la misma hoja, el mismo escritor y el mismo SQL. Alternativa descartada: partirlo en dos, que dejaría la hoja de gasto a medias.

**D2 · ¿Quién calcula las partes por porcentaje y proporciones?** → La página, con lógica pura de `shared-core` portada del iPhone. El gateway recibe el monto de cada persona y el tipo de reparto, y comprueba que sumen al céntimo.
Por qué: el iPhone guarda exactamente eso (monto por persona y tipo). Alternativa descartada: guardar los porcentajes, que la base no tiene.

**D3 · Al cambiar el importe de un gasto por porcentaje o proporciones** → Se conserva el modo y se recalculan las partes: 70/30 de 100 pasa a 84/36 de 120.
Por qué: es la prueba de cierre de GRU-05. Con montos exactos no se recalcula nada: se avisa de lo que falta o sobra.

**D4 · Lo pagado, en tu cuenta (GRU-08)** → Dos pasos: primero el gasto o el pago en el grupo, por el gateway; después tu registro, con funciones nuevas en la base. Si el segundo no se puede, el gasto se queda en el grupo y el aviso dice que falta completarlo.
Por qué: el gasto va cifrado y solo lo escribe el gateway; es el mismo patrón que «Compartido» en la Bandeja. Alternativa descartada: una sola transacción, que mezclaría la llave de Grupos con los registros personales.

**D5 · ¿La cuenta es obligatoria en la web?** → No. Se ofrece y, si no se elige, se dice que falta completarlo.
Por qué: una cuenta «solo Grupos» no tiene cuentas, y quien no tenga una en esa moneda no podría apuntar el gasto.

**D6 · «Deshacer» un pago (GRU-26)** → Se ofrece mientras dura el aviso y solo si el pago no dejó un registro en tus cuentas.
Por qué: es la regla del iPhone; ese registro va suelto y quedaría huérfano. Alternativa descartada: borrar también el registro.

**D7 · «No me llegó» (GRU-06)** → Borra el pago, previa pregunta, como el iPhone. «Sí, lo recibí» solo lo puede hacer quien recibe, y lo comprueba la base.

**D8 · Las monedas (GRU-09)** → Las 54 de Yala, con las que el grupo ya usa primero. El gateway rechaza un código que no sea de Yala.

**D9 · Compatibilidad sin el SQL `web9_13`** → Crear con cualquier reparto, categoría o moneda funciona igual. Editar a porcentaje o proporciones se guarda como montos exactos (mismas cifras). Cambiar la categoría al editar, confirmar un pago y dejarlo en tu cuenta dicen que no se pudo, sin escribir nada a medias.

**D10 · El pago en tu cuenta no escribe la pata de «Grupos»** → Solo el registro de tu cuenta y una marca aprobada; la pata virtual la crea el iPhone al puentear (`GroupTransactionBridge.bridgeSettlement`).
Por qué: el iPhone la borra y la recrea siempre; escribirla en la web la duplicaría hasta la siguiente sincronización.

**D11 · Corte por compactaciones (ADR-152 de casa)** → Este PR entrega la base de datos, el gateway y el cálculo de los repartos. Las pantallas y el Worker de la web van en una continuación. Sustituye a D1.
Por qué: la sesión pasó de cinco compactaciones de contexto. Lo entregado está probado y no cambia nada visible por sí solo.
