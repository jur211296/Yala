Yala
# Navegación, el ojo y la primera vez en la web
---
card: YAL-882
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-panel-cifra, Yala/paridad3-nuevo-registro, Yala/paridad2-plan-gratis, Yala/paridad2-ajustes, Yala/paridad3-salud-financiera
toca: webapp/src/client/app/Panel.tsx, webapp/src/client/app/navegacion.ts, Yala/App/Views/Shared/AmountPrivacy.swift, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/i18n/es.ts, webapp/src/client/i18n/areas/navegacion.ts, webapp/src/client/i18n/areas/panel.ts, webapp/src/client/app/Onboarding.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/i18n/areas/onboarding.ts, webapp/src/worker/onboarding.ts, webapp/test/paridad3-navegacion-bienvenida/, YalaTests/Paridad3NavegacionBienvenida/, tickets/backlog/2026-12-29-paridad-navegacion-y-ojo.md, tickets/done/2026-12-29-paridad-navegacion-y-ojo.md, tickets/backlog/2026-12-29-paridad-bienvenida.md, tickets/done/2026-12-29-paridad-bienvenida.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Panel: elegir la cifra grande, filtrar y tocar la distribución en la web», «Nuevo registro, favoritos y lectura con IA iguales en la web», «Salud financiera: abrir cada parte y proponer cómo subir la nota en la web», «Aplicar en la web las mismas reglas del plan gratis», «Cambiar la moneda y administrar la cuenta desde la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-navegacion-y-ojo.md` — **Navegación: el ojo, «Más» y el «+»**. Ocultar montos tapa lo mismo, y «Más» y el «+» ofrecen lo mismo. (PANEL-38, PANEL-39, PANEL-40, PANEL-41, PANEL-47)
   - `tickets/backlog/2026-12-29-paridad-bienvenida.md` — **La primera vez en la web**. Primeros pasos, tutoriales y un Panel vacío que no manda al iPhone. (AJU-24, AJU-25, PANEL-48)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-navegacion-bienvenida/` y las del iPhone en `YalaTests/Paridad3NavegacionBienvenida/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-882` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-882.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

*Escrito el 2026-12-30 (noche), antes de tocar código. Modo nocturno: nada de esto es una decisión vital.*

**Base.** La rama nace de `origin/2.4` y va montada sobre los PR 1824 (Panel) y 1825 (Salud), que tocan las mismas pantallas y siguen
en auto-merge. No se espera a su CI.

**Medido.** Ningún arreglo estaba hecho, salvo que la barra ya dice «Compartido» en vez de «Grupos». No hace falta SQL: `userName` y
`expensesOnlyMode` ya están en la lista de `web_apply_pref` (web7_03) y `web_upsert_account` acepta la tarjeta de crédito.

| Decisión | Qué se hace | Por qué |
|---|---|---|
| Qué tapa el ojo en el iPhone | Todos los montos de la app, también en hojas y detalles | Decisión 9 de Jürgen |
| Qué queda a la vista | El campo donde se escribe un monto, los ejemplos de los tutoriales y lo que se comparte con otros | Escribir a ciegas no sirve, un ejemplo no es dinero de la persona, y una imagen con «•••••» no le dice nada a quien la recibe |
| Dónde se tapa | En `AppPreferences.currency` y el entorno de la raíz, no pantalla por pantalla | Son 366 llamadas en 174 archivos: una pantalla nueva sale tapada sin acordarse |
| ¿El ojo viaja entre aparatos? | No: cada uno guarda el suyo | Es la privacidad de ese aparato, como ya decidía la app |
| Pestañas y «Más» en la web | Se guardan en el navegador, por persona | Es lo que hace la app (por aparato) y una de las dos opciones del ticket |
| Tope de pestañas | Tres además de Panel, y de fábrica las de hoy | Lo dice el ticket, y nadie ve cambiar su barra |
| «Más» | Dos accesos grandes con su descripción y las secciones en filas de solo título | Es la vista de la app (opción B del 11-dic) |
| Lo que solo tiene la web en «Más» | Bandeja, Yala IA y Buscar, en «Más herramientas» | No se pierde ningún acceso de hoy |
| El «+» del celular | Un toque abre Manual, Voz, Imagen y Yala IA | En la computadora «Registrar» sigue directo: el ticket habla del celular |
| Alta en la web | Nombre, para qué quieres Yala, moneda, cuentas y categorías | El orden de la app |
| «Solo anotar mis gastos» en el alta | Una cuenta, sin tipo ni saldo | Como la app |
| Tarjeta en el alta | Se escribe lo que debes y se guarda en negativo; sin días de corte | Como la app: los días se ponen después, en la cuenta |
| Primeros pasos en la web | Seis pasos, los de la app menos el de la pantalla de inicio; se marcan con los datos de verdad y se pueden cerrar | El séptimo solo existe en el iPhone |
| Quién los ve | Quien abre el Panel sin registros. Quien ya usaba la web, no | No molestar a quien ya sabe |
| Tutoriales | Una fila en Ayuda a yala-app.pe/guias, con «En español» en los demás idiomas | Las guías solo existen en español (medido: responden 200) |
