Yala
# Metas y categorías: fechas, íconos, explicaciones y textos
---
card: YAL-871
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-presupuestos, Yala/paridad2-categorias, Yala/paridad2-pagos-metas
toca: webapp/src/client/app/Metas.tsx, webapp/src/client/i18n/areas/metas.ts, webapp/src/worker/escrituraPlanificacion.ts, Yala/App/Services/AppPreferences.swift, Yala/App/ViewModels/CategoryDetailViewModel.swift, Yala/App/Views/Categories/SubcategoryDetailView.swift, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/formulario.tsx, webapp/src/client/app/simbolos.ts, webapp/src/client/i18n/areas/ajustes.ts, webapp/src/worker/lecturas/catalogos.ts, webapp/test/paridad3-metas-categorias/, YalaTests/Paridad3MetasCategorias/, tickets/backlog/2026-12-29-paridad-metas-remates.md, tickets/done/2026-12-29-paridad-metas-remates.md, tickets/backlog/2026-12-29-paridad-categorias-remates.md, tickets/done/2026-12-29-paridad-categorias-remates.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Presupuestos: crear con alertas, otros meses, asistente y propuestas en la web», «Completar categorías y etiquetas en la web», «Marcar pagos como pagados y usar el dinero de las metas en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-metas-remates.md` — **Metas: fechas y textos**. No deja poner una fecha pasada y avisa si lo mensual no alcanza. (PRE-44, PRE-47, PRE-48, PRE-49, PRE-51, PRE-52)
   - `tickets/backlog/2026-12-29-paridad-categorias-remates.md` — **Categorías: íconos y explicaciones**. Los mismos íconos, colores y ayudas al crear una categoría o una etiqueta. (CTA-57, CTA-58, CTA-59, CTA-60, CTA-64, CTA-66)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-metas-categorias/` y las del iPhone en `YalaTests/Paridad3MetasCategorias/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-871` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-871.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Decidido el 2026-12-30 sin preguntar (todo menor y reversible):

- **Base.** El PR 1811 (cuentas) cambia los mismos ficheros (paleta de colores, rutas de escritura). La rama nace encima de él para no
  chocar; tiene integración automática y sus checks de la web pasan.
- **CTA-58, avisar en la app.** Igual que en la web y que en las etiquetas de la app: el nombre repetido no se guarda y se dice por
  qué. Una categoría que ya estaba repetida se puede seguir editando mientras no se toque su nombre, en los dos lados.
- **CTA-64, el orden de las etiquetas.** Viaja en la cuenta y además se puede cambiar en la web: si solo se leyera, seguiría siendo
  cierto que «solo se cambia en la app». Por eso hay SQL (`web9_25`). El orden que ya tenías en el iPhone sube una vez.
- **CTA-57, los íconos.** Son 187 en 22 grupos (el ticket dice 23; contados en el código). El grupo de hojas y árboles se llama
  «Necesidad» en la app por error: pasa a «Naturaleza» en los dos lados, para no copiar el fallo a la web.
- **PRE-48.** Una meta que ya tenía una fecha pasada se puede editar sin tocar la fecha. El servidor lo exige, no solo el campo.
- **PRE-47.** Con la meta cumplida tampoco se llega a «Agregar» desde la hoja de «Retirar».
