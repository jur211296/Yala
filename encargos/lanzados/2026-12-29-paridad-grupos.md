Yala
# Conservar los repartos de gastos de grupo en la web
---
card: YAL-824
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: gateway/src/web/groupsWriter.ts, shared-core/src/logic/groupBalances.ts, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/worker/groups.ts, webapp/src/worker/groupsWrite.ts, shared-core/src/logic/groupSplit.ts, webapp/test/paridad-grupos/, tickets/backlog/2026-12-29-paridad-grupos-repartos-que-no-cambian.md, tickets/done/2026-12-29-paridad-grupos-repartos-que-no-cambian.md
---

## Contexto

Escrito el 2026-12-29 10:45 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-grupos-repartos-que-no-cambian.md` — **Grupos: editar un gasto no cambia lo que debe cada uno**. Corregir el nombre de un gasto en la web no mueve céntimos ni reparte la parte de quien ya salió. (GRU-01, GRU-02, GRU-03, GRU-04, GRU-27, GRU-24)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. Ninguna de las decisiones de producto aprobadas hoy afecta a este encargo.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si el PR toca el gateway, indícalo en el PR: Dan despliega el gateway después del merge.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-grupos/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-824` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

## Paso 0

- **SQL.** El servidor solo aceptaba miembros activos al editar (`web_update_group_expense`). Jürgen eligió la opción A: SQL nuevo, marcha atrás y prueba en este PR, con el nombre `web9_04_editar_gasto_con_quien_salio.sql`. No lo aplica esta sesión.
- **Orden del céntimo (GRU-01).** Manda el gateway, no la página: estado del miembro, nombre y clave, como `GroupService.fetchMembers`. La página usa el mismo orden para la vista previa.
- **Conservar el reparto (GRU-03).** Lo garantiza el gateway con las partes guardadas, aunque la página mande solo los participantes. El tipo de reparto no viaja si no cambia nada.
- **Quien salió (GRU-04).** Se admite solo en los gastos en los que ya estaba. En la hoja sale con «Salió».
- **Saldar con quien salió (GRU-27).** Primera opción del ticket: se esconde el botón. El servidor no cambia.
- **Todo o una parte (GRU-24).** Textos y reglas de la hoja 2.3 del iPhone (`SettlementSaldar23Logic`).
- **iOS no se toca**: la app ya hace todo esto y es la referencia.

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
