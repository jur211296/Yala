Yala
# Completar categorías y etiquetas en la web
---
card: YAL-848
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-cuentas
toca: Yala/App/ViewModels/CategoriesSettingsListViewModel.swift, Yala/App/ViewModels/SubcategorySelectorViewModel.swift, Yala/App/Views/Categories/SubcategoryDetailView.swift, shared-core/src/toolCore.ts, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/i18n/areas/ajustes.ts, webapp/src/worker/escrituraCatalogos.ts, webapp/src/worker/lecturas/catalogos.ts, webapp/supabase/web9_08_paridad_categorias.sql, webapp/supabase/web9_08_paridad_categorias_rollback.sql, webapp/test/paridad2-categorias/, YalaTests/Paridad2Categorias/, tickets/backlog/2026-12-29-paridad-categorias-y-etiquetas-1.md, tickets/done/2026-12-29-paridad-categorias-y-etiquetas-1.md, tickets/backlog/2026-12-29-paridad-categorias-y-etiquetas-2.md, tickets/done/2026-12-29-paridad-categorias-y-etiquetas-2.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión comparte con «Corregir el saldo y eliminar cuentas desde la web» la escritura de catálogos y puede necesitar SQL parecido. Arranca cuando esa sesión haya terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-categorias-y-etiquetas-1.md` — **Categorías y etiquetas completas (1 de 2)**. Eliminar categorías y etiquetas, con el mismo orden y el mismo color que en el iPhone. (CTA-51, CTA-52)
   - `tickets/backlog/2026-12-29-paridad-categorias-y-etiquetas-2.md` — **Categorías y etiquetas completas (2 de 2)**. Eliminar categorías y etiquetas, con el mismo orden y el mismo color que en el iPhone. (CTA-54, CTA-55, CTA-56, CTA-63, CTA-65)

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

   - Este trabajo lleva SQL. Prepáralo en `webapp/supabase/web9_08_paridad_categorias.sql` y su marcha atrás en `webapp/supabase/web9_08_paridad_categorias_rollback.sql`, con su prueba, siguiendo el formato de las migraciones anteriores. Antes de usar ese nombre, confirma que no exista en `origin/2.4` ni en los PR abiertos; si está ocupado, usa el siguiente libre desde `web9_07` en adelante. No modifiques `webapp/supabase/web6_01_escritura_personal.sql`: añade una migración nueva. **No apliques el SQL en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-categorias/` y las de iOS en `YalaTests/Paridad2Categorias/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-848` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-848.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> D1 la contestó el bot dueño; las demás, resueltas en autónomo. Se discuten en el PR.

**D1 · ¿Qué orden manda en las categorías (CTA-52)?** → El guardado, en los dos lados. El iPhone lo respeta en Ajustes y al registrar, deja cambiarlo arrastrando, ya no reordena por nombre al guardar, y una subcategoría nueva va al final. «Ordenar» se queda en la web.
Por qué: Jürgen dejó dicho que las preguntas de las sesiones de Yala se contestan con la opción recomendada. Descartadas: quitar «Ordenar» de la web, y que el iPhone solo lo lea.

**D2 · ¿Qué pasa con lo que cuelga de lo que se elimina?** → Lo mismo que en la app. Al mover una categoría viajan registros, pagos, favoritos, pendientes, presupuestos, flujo de caja y lo aprendido de los comercios. Al eliminar una subcategoría se mueven solo sus registros y lo demás se queda sin subcategoría; la web lo avisa antes.
Por qué: es un encargo de paridad. Descartada: que en la web viaje todo también con una subcategoría, porque el mismo gesto daría dos resultados.

**D3 · ¿Se pueden borrar desde la web registros de Grupos o patas de una transferencia al eliminar una subcategoría?** → No, solo moverlos.
Por qué: el siguiente sync devolvería los de Grupos y una transferencia se quedaría coja; es la misma regla que al eliminar una cuenta (web9_07).

**D4 · ¿Cómo se reconoce «Ajustes de saldo» o la transferencia, si la nube no guarda su papel?** → Con la regla de la app, sembrada por Yala y con uno de sus nombres, escrita en el SQL; una prueba compara la lista con la de Swift.
Por qué: moverlos convertiría saldos iniciales en gastos. Descartada: comprobarlo solo en el Worker.

**D5 · ¿Qué se ve sin el SQL aplicado?** → No sale «Eliminar»; crear, editar, el color y el máximo de 20 siguen funcionando.
Por qué: el encargo pide que la web no se rompa.

**D6 · ¿Dónde se mide el máximo de 20 de una etiqueta?** → En la página y en el Worker se cuentan letras como en Swift (un emoji es una); la base cuenta igual salvo rarezas y solo frena lo que pasa de 20.
Por qué: `length()` cuenta códigos, y una bandera son dos.

**D7 · ¿Qué se arregla de la revisión aparte del SQL?** → Tres de cinco: una subcategoría de sistema no se puede renombrar en la web y se reconoce aunque un iPhone la renombrara; un presupuesto que el iPhone sube a la vez no se pisa; y eliminar funciona con 20.000 registros.
Por qué: los otros dos piden que coincidan milisegundos entre dos pestañas, o que el SQL no esté aplicado.
