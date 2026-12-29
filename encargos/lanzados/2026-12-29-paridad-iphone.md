Yala
# Corregir en el iPhone borrado de pagos, devoluciones y otros cálculos
---
card: YAL-830
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Logic/Calculators/SankeyFlowCalculator.swift, Yala/App/Logic/Helpers/NeedTrendHelper.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/Services/EntityDeletionService.swift, webapp/src/client/app/PagoDetalle.tsx, webapp/src/worker/escrituraPlanificacion.ts, Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/App/Logic/Calculators/PivotTableCalculator.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/Resources/es.lproj/Localizable.strings, Yala/Services/FilterService.swift, webapp/test/paridad-iphone/, YalaTests/ParidadIphone/, tickets/backlog/2026-12-29-paridad-errores-de-la-app-1.md, tickets/done/2026-12-29-paridad-errores-de-la-app-1.md, tickets/backlog/2026-12-29-paridad-errores-de-la-app-2.md, tickets/done/2026-12-29-paridad-errores-de-la-app-2.md
---

## Contexto

Escrito el 2026-12-29 10:46 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-errores-de-la-app-1.md` — **iPhone: cuentas y avisos que hoy fallan en la app (1 de 2)**. Aquí la web lo hace bien: borrar un pago no debe borrar tus registros, y una devolución debe restar en los gráficos. (PAGO-07, EST-07, EST-08)
   - `tickets/backlog/2026-12-29-paridad-errores-de-la-app-2.md` — **iPhone: cuentas y avisos que hoy fallan en la app (2 de 2)**. Aquí la web lo hace bien: borrar un pago no debe borrar tus registros, y una devolución debe restar en los gráficos. (EST-02, EST-50, REG-27, PANEL-50, PAGO-64, AJU-33)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - Una devolución resta en los gráficos por categoría en los dos lados.
   - Eliminar un pago planificado no borra registros.
   - El ojo tapa todos los montos, como la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - La decisión de hoy sobre devoluciones reemplaza la del 23-dic, que sumaba importes sin signo. Puedes cambiar únicamente las mismas cadenas de texto en los `Yala/Resources/*.lproj/Localizable.strings` de los demás idiomas.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-iphone/` y `YalaTests/ParidadIphone/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-830` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

## Paso 0

Decidido antes de escribir, con el código de la web como referencia (29-dic-2026):

- **Flujo (EST-07):** cada movimiento suma hacia su lado, con signo. Lo que queda en cero o negativo no se dibuja, como en la web («lo devuelto de más no es un recorrido»), y el total del flujo es lo dibujado. Una subcategoría de una categoría que no se dibuja, tampoco.
- **Necesidades (EST-08):** el punto de cada día guarda el neto con signo; el valor absoluto queda solo en el alto de la barra. Total, filas, porcentajes, comparación y promedio salen del neto. Obliga a tocar `NeedTrendWidget.swift`, fuera del `toca:`, que nadie más edita.
- **Etiquetas:** siguen sumando magnitudes en los dos lados; ningún arreglo de estos tickets las nombra.
- **Suscripciones (EST-02):** el multiplicador mensual pasa a una pieza común que usan Estadísticas y Yala IA. La cifra de Compromisos que lee la IA tenía el mismo fallo y va con ella.
- **Comparativa (EST-50):** etiqueta, moneda y necesidad heredan el lado de la fila de arriba; sin fila de arriba, igual que hoy.
- **«Nota contiene…» (REG-27):** la regla de Buscar (`localizedStandardContains`), en una función que usan `FilterService` y las tartas del Panel, que tenían su copia.
- **TEA (PAGO-64):** si el texto del campo es el que puso la app, se guarda la TEA exacta de la que salió.
- **Eliminar un pago (PAGO-07):** la app desvincula todos sus registros y quita solo sus borradores pendientes. La web quita el borrador pendiente con las funciones de `web9_01`, sin SQL nuevo, y ofrece «Deshacer» unos segundos, como la app.
- **Textos (PANEL-50, AJU-33):** los de la web en los 16 idiomas; en el navegador vinculado se quita «en lectura».

