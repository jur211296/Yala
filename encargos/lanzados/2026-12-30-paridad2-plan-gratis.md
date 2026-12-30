Yala
# Aplicar en la web las mismas reglas del plan gratis
---
card: YAL-860
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Logic/Conciliador/ConciliadorLogica.swift, Yala/App/Logic/Conciliador/ConciliadorModelo.swift, webapp/src/client/app/CandadoProIPhone/CandadoProIPhone.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/Cuentas.tsx, webapp/src/client/app/Onboarding.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/worker/conciliador.ts, webapp/src/worker/escrituraCatalogos.ts, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/onboarding.ts, webapp/test/paridad2-plan-gratis/, YalaTests/Paridad2PlanGratis/, tickets/backlog/2026-12-29-paridad-plan-gratis-mismas-reglas.md, tickets/done/2026-12-29-paridad-plan-gratis-mismas-reglas.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-plan-gratis-mismas-reglas.md` — **Plan gratis: las mismas reglas**. Los límites de cuentas y presupuestos y las pruebas gratis son iguales en los dos lados. Pide tu decisión. (AJU-01, AJU-07, AJU-08, AJU-09, AJU-10, AJU-11)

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

   En este encargo aplican directamente: Los límites del plan gratis (cuentas y presupuestos) son iguales en la web que en el iPhone. La prueba gratis sigue una sola regla, contada en la cuenta y no en cada aparato: la de la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_07` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-plan-gratis/` y las de iOS en `YalaTests/Paridad2PlanGratis/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-860` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-860.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · ¿Cabe en un PR?** → Sí, uno solo, aunque pasa de 15 archivos.
Por qué: el encargo pide no dejar ningún arreglo, y las seis diferencias comparten la misma regla. Alternativa descartada: partirlo; la mitad dejaría a la app y a la web con reglas distintas.

**D1 · ¿Dónde se cuenta la prueba gratis del iPhone?** → En la cuenta de Yala, en el gateway: voz y fotos en el mismo contador que ya usa la web; la conciliación, en la misma fila de la D1 (`conciliador_web_uso`).
Por qué: es la decisión 3 de Jürgen («contada en la cuenta y no en cada aparato») y no se puede cumplir sin tocar `gateway/`, que no está en `toca:`. Alternativa descartada: contar en el teléfono y sincronizar una preferencia; reinstalar o borrar la preferencia la repondría.

**D2 · ¿Y quien usa la app sin cuenta de Yala (datos en iCloud)?** → La misma regla (5 dictados, 5 fotos y una conciliación al mes), contada en el teléfono, que es lo único que hay.
Por qué: sin cuenta no hay dónde contarla, y en modo privado la app no manda a nadie quién es. Alternativa descartada: dejarlos con la regla vieja; serían dos planes gratis.

**D3 · ¿Qué gasta una conciliación en el iPhone?** → Solo la conciliación del mes. Leer sus páginas deja de gastar las 5 fotos de prueba y tiene su propio tope diario.
Por qué: en el iPhone el estado de cuenta lo lee la IA (hasta 10 páginas) y en la web lo lee el navegador; si gastara fotos, la segunda conciliación del ejemplo no podría hacerse. Alternativa descartada: subir el cupo de fotos.

**D4 · ¿Dónde se aplica el límite de cuentas y presupuestos?** → En el Worker, con el mismo conteo que la app (cada tarjeta cuenta una vez; ni archivadas, ni la de Grupos). Sin SQL.
Por qué: el plan vive en la D1, que la base no ve. Si el plan no se puede leer, deja pasar y lo registra: frenar a quien paga es peor. Alternativa descartada: ponerlo en las funciones `web_*`.

**D5 · ¿La hoja de «terminó Pro» bloquea la web, como en el iPhone?** → No: sale al abrir y tiene «Más tarde».
Por qué: la web sabe del plan por un aviso de Apple que puede llegar tarde; bloquear obligaría a archivar a alguien que sí renovó. Alternativa descartada: bloquear.

**D6 · ¿A quién le sale?** → A quien tuvo Pro en esta cuenta y pasa del límite, como en la app. Quien pasó del límite creando en la web sin haber tenido Pro conserva todo y no puede crear más.

**D7 · Comprar Pro en la web (AJU-09)** → El mínimo del ticket: la tabla de qué incluye Pro y la oferta vigente con su fecha. La compra sigue en el iPhone: exige decidir una pasarela.
