Yala
# Grupos: la lista, buscar y los mismos nombres
---
card: YAL-879
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-grupos-administrar
toca: Yala/App/Logic/BuscarEnGrupo/BuscarEnGrupoLogic.swift, Yala/Services/Groups/GroupService.swift, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/grupos.ts, webapp/src/client/i18n/es.ts, webapp/src/worker/groups.ts, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/grupos-detalle.css, webapp/test/paridad3-grupos-lista/, YalaTests/Paridad3GruposLista/, tickets/backlog/2026-12-29-paridad-grupos-lista-y-textos-1.md, tickets/done/2026-12-29-paridad-grupos-lista-y-textos-1.md, tickets/backlog/2026-12-29-paridad-grupos-lista-y-textos-2.md, tickets/done/2026-12-29-paridad-grupos-lista-y-textos-2.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Grupos: configurar, administrar, invitar, entrar e importar desde la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-grupos-lista-y-textos-1.md` — **Grupos: la lista, buscar y los nombres (1 de 2)**. Mismo orden, mismos datos por fila y los mismos nombres. (GRU-28, GRU-36, GRU-32, GRU-33, GRU-37)
   - `tickets/backlog/2026-12-29-paridad-grupos-lista-y-textos-2.md` — **Grupos: la lista, buscar y los nombres (2 de 2)**. Mismo orden, mismos datos por fila y los mismos nombres. (GRU-38, GRU-41, GRU-60, GRU-64)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-grupos-lista/` y las del iPhone en `YalaTests/Paridad3GruposLista/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-879` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-879.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí, uno solo.
Por qué: el arreglo es casi todo de la web y toca las mismas pantallas. Alternativa descartada: partir web e iPhone, porque el buscador quedaría distinto entre los dos.

**D2 · Orden de la lista (GRU-37)** → Alfabético en los dos lados, sin distinguir mayúsculas ni tildes; archivados al final.
Por qué: la app ya lo hace y un orden fijo no mueve los grupos al pagar. Alternativa descartada: primero los que tienen deudas, porque la fila ya enseña la deuda y la cabecera el total.

**D3 · Pestañas (GRU-32)** → Gastos · Saldos · Estadísticas; abre en Gastos y los pagos confirmados salen en su día. Los enlaces viejos `?pestana=pagos` abren Gastos. Personas conserva sus pestañas.
Por qué: es lo que hace la app. Alternativa descartada: dejar además la pestaña Pagos, porque duplica la lista.

**D4 · Buscador (GRU-28)** → Misma regla en los dos: descripción, nota, categoría, quien pagó o cobró e importe, también en pagos. La nota y la categoría pasan a la app.
Por qué: el ticket pide valorarlo y es una línea en la app. Alternativa descartada: quitarlas de la web.

**D5 · Neto (GRU-36)** → En moneda principal, con la tasa de hoy; si falta la tasa de una divisa no se enseña. En una cuenta solo de Grupos tampoco, igual que en la app. El ojo tapa las cifras.
Por qué: decisión 9 de Jürgen y paridad con la app. Alternativa descartada: convertir a la moneda del primer grupo.

**D6 · Nombres (GRU-33)** → La sección se llama «Compartido»; dentro, el control sigue diciendo «Grupos | Personas», como en la app.
Por qué: «Compartido | Personas» no se entiende. Alternativa descartada: renombrar todo.

**D7 · Íconos (GRU-41)** → El selector que la web ya usa en categorías, con sus 22 temas, y color propio.
Por qué: una sola pieza. Alternativa descartada: ampliar la rejilla propia de grupos.

**D8 · Gasto sin categoría (GRU-60)** → El ícono sale del tipo de reparto guardado, como en la app.
Por qué: es el mismo dato. Alternativa descartada: deducirlo de las partes.

**D9 · Varias palabras al buscar** → En la app, como en la web, cada palabra puede estar en un campo distinto: «cena carla» encuentra la cena que pagó Carla.
Por qué: lo vio el revisor del gate; sin eso los dos buscadores no contestaban igual. Alternativa descartada: buscar la frase entera en los dos, que encuentra menos.
