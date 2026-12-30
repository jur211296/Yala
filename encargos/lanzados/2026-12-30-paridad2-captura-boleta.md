Yala
# Leer fotos con IA sin perder nada y dividir boletas como en el iPhone
---
card: YAL-854
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/DividirBoleta.tsx, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/client/app/dividir-boleta.css, webapp/src/worker/groupsWrite.ts, webapp/src/worker/ia.ts, webapp/test/paridad2-captura-boleta/, tickets/backlog/2026-12-29-paridad-ia-captura-sin-perder-nada.md, tickets/done/2026-12-29-paridad-ia-captura-sin-perder-nada.md, tickets/backlog/2026-12-29-paridad-dividir-boleta-1.md, tickets/done/2026-12-29-paridad-dividir-boleta-1.md, tickets/backlog/2026-12-29-paridad-dividir-boleta-2.md, tickets/done/2026-12-29-paridad-dividir-boleta-2.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-ia-captura-sin-perder-nada.md` — **Leer con IA sin perder nada**. Lo que lees de una foto va a la Bandeja si cierras, y usa la cuenta de su moneda. (NUEVO-40, NUEVO-41, NUEVO-43, NUEVO-44, NUEVO-45, NUEVO-47)
   - `tickets/backlog/2026-12-29-paridad-dividir-boleta-1.md` — **Dividir boleta: propina, porciones e imagen (1 de 2)**. La propina se recalcula, un plato se parte y el reparto se comparte como imagen. (NUEVO-53, NUEVO-90, NUEVO-54, NUEVO-55)
   - `tickets/backlog/2026-12-29-paridad-dividir-boleta-2.md` — **Dividir boleta: propina, porciones e imagen (2 de 2)**. La propina se recalcula, un plato se parte y el reparto se comparte como imagen. (NUEVO-52, NUEVO-56, NUEVO-57, NUEVO-59)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-captura-boleta/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-854` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-854.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno, bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Hace falta SQL?** → No. El rol de lectura de la web ya lee la tabla `accounts` entera (`mcp0_01`), con el número de cuenta y las reglas de captura, y la memoria de comercios ya tiene función (`web_merchant_memory`, web9_03).
Por qué: se midió en los `grant`. Si web9_03 no está aplicado, la categoría habitual sale solo de los registros.

**D2 · ¿Dónde se decide la cuenta?** → En el Worker, con un port de `CuentaSolaAlLeer` y sus reglas. El número de cuenta no sale del Worker: a la página le llega la cuenta elegida y el motivo.
Por qué: la regla «ni saldos ni números al modelo» sigue, y la página tampoco los necesita. Alternativa descartada: decidir en la página, que obligaría a mandarle los números.

**D3 · Un repetido, ¿se marca o se quita?** → Se quita, como en el iPhone, y un aviso dice cuántos y si ya esperaban en la Bandeja. Dos importes iguales en monedas distintas, o un gasto y un ingreso, no son repetidos.
Por qué: es la regla del iPhone; el aviso evita que parezca que la IA no lo leyó.

**D4 · Al cerrar la hoja** → Lo que falta por guardar va a la Bandeja y se avisa. Lo que no tiene monto no cabe en la Bandeja: la hoja se queda abierta una vez y lo marca; si se cierra otra vez, se pierde solo eso.
Por qué: la cola de la Bandeja exige un monto. Alternativa descartada: perderlo en silencio. Vale igual al cambiar de modo, empezar de nuevo o pasar a mano.

**D5 · Categoría habitual frente a la que lee la IA** → En una foto manda lo que la persona suele usar; en texto y voz, la que dijo la frase y después la habitual.
Por qué: es el orden del iPhone (`VisionDraftFactory` y la nota de voz).

**D6 · «Recordar» una regla que ya está en otra cuenta** → Pregunta si se pasa, como la app. Si la cuenta es una línea de una tarjeta, la regla se guarda en la tarjeta.

**D7 · Propina en un grupo** → Desde Personas nace incluida en proporción, como pide el ticket. En un grupo se sigue eligiendo cómo entra.
Por qué: Jürgen decidió el 2026-11-05 que en un grupo la propina nunca entra con un reparto por defecto. En los dos casos el porcentaje se guarda y se recalcula.

**D8 · «Registrar mi parte»** → Abre Nuevo registro con el monto, la moneda y la descripción. «Dejarla en la Bandeja» queda como segunda opción.
