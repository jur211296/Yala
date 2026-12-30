Yala
# Cuentas y tarjetas: orden, formulario, detalle y varias monedas en la web
---
card: YAL-869
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-conciliar, Yala/paridad2-categorias, Yala/paridad2-plan-gratis, Yala/paridad2-mi-mes
toca: webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/Cuentas.tsx, webapp/src/client/i18n/areas/cuentas.ts, webapp/src/worker/escrituraCatalogos.ts, webapp/src/worker/lecturas/cuentas.ts, webapp/src/client/app/Conciliador.tsx, Yala/App/ViewModels/Accounts/AccountFormViewModel.swift, webapp/src/worker/lecturas/preferencias.ts, Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift, webapp/src/client/app/Panel.tsx, webapp/src/client/app/formulario.tsx, webapp/test/paridad3-cuentas/, YalaTests/Paridad3Cuentas/, tickets/backlog/2026-12-29-paridad-cuentas-tarjetas-1.md, tickets/done/2026-12-29-paridad-cuentas-tarjetas-1.md, tickets/backlog/2026-12-29-paridad-cuentas-tarjetas-2.md, tickets/done/2026-12-29-paridad-cuentas-tarjetas-2.md, tickets/backlog/2026-12-29-paridad-cuentas-lista-y-orden-1.md, tickets/done/2026-12-29-paridad-cuentas-lista-y-orden-1.md, tickets/backlog/2026-12-29-paridad-cuentas-lista-y-orden-2.md, tickets/done/2026-12-29-paridad-cuentas-lista-y-orden-2.md, tickets/backlog/2026-12-29-paridad-cuentas-formulario-y-detalle-1.md, tickets/done/2026-12-29-paridad-cuentas-formulario-y-detalle-1.md, tickets/backlog/2026-12-29-paridad-cuentas-formulario-y-detalle-2.md, tickets/done/2026-12-29-paridad-cuentas-formulario-y-detalle-2.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Conciliar: cuotas, cierre y lectura de fotos y archivos con contraseña en la web», «Completar categorías y etiquetas en la web», «Aplicar en la web las mismas reglas del plan gratis», «Llevar «Mi mes» a la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-cuentas-tarjetas-1.md` — **Tarjetas: varias monedas, corte y diseño (1 de 2)**. Añades otra moneda a una tarjeta, pones su corte y ves su diseño. (CTA-22, CTA-25, CTA-26)
   - `tickets/backlog/2026-12-29-paridad-cuentas-tarjetas-2.md` — **Tarjetas: varias monedas, corte y diseño (2 de 2)**. Añades otra moneda a una tarjeta, pones su corte y ves su diseño. (CTA-35, CTA-13, CTA-43, CTA-44)
   - `tickets/backlog/2026-12-29-paridad-cuentas-lista-y-orden-1.md` — **Cuentas: tu orden y tu dinero (1 de 2)**. El orden, el ícono y qué cuentas suman en «Tu dinero hoy» valen en los dos lados. (CTA-23, PANEL-32, CTA-34, CTA-36)
   - `tickets/backlog/2026-12-29-paridad-cuentas-lista-y-orden-2.md` — **Cuentas: tu orden y tu dinero (2 de 2)**. El orden, el ícono y qué cuentas suman en «Tu dinero hoy» valen en los dos lados. (CTA-37, CTA-39, CTA-41)
   - `tickets/backlog/2026-12-29-paridad-cuentas-formulario-y-detalle-1.md` — **Cuentas: crear con ayuda y ver el detalle (1 de 2)**. Asistente, número de cuenta, gráfica de entradas y salidas y los mismos textos. (CTA-38, CTA-29)
   - `tickets/backlog/2026-12-29-paridad-cuentas-formulario-y-detalle-2.md` — **Cuentas: crear con ayuda y ver el detalle (2 de 2)**. Asistente, número de cuenta, gráfica de entradas y salidas y los mismos textos. (CTA-32, CTA-33, CTA-46, CTA-48, CTA-49)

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

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_11` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos, y que no lo use otra sesión de estas olas. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-cuentas/` y las del iPhone en `YalaTests/Paridad3Cuentas/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-869` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-869.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0

Decidido antes de escribir (30-dic-2026):

- **CTA-32, si la web quiere el asistente:** preguntado al bot con tres opciones. Recomendada: llevarlo, con «Usar formulario». **Jürgen contestó a las 10:35: sí, la recomendada**, y en general los mismos asistentes que el iPhone donde los haya. Pagos y Grupos son de otras sesiones: quedan como continuación.
- **CTA-34:** de las dos salidas del ticket, la app conserva el ícono (el encargo ya pone `AccountFormViewModel.swift` en su lista); el selector de la web se queda.
- **CTA-39:** las dos mitades. La hoja del iPhone gana su selector, y la web abre la cuenta en el período del Panel: solo con el selector, el ejemplo seguía dando mes y año.
- **CTA-35:** leer, pintar y editar. En la lista y en la tira del Panel solo se pinta el diseño que la persona eligió, para no cambiar el rediseño del 28-dic a quien nunca tocó sus tarjetas.
- **SQL:** `web9_23`, con tres funciones que cambian solo lo de una cuenta. Aparte de `web_pref_keys()`, como web9_18 y web9_22, para que el orden entre migraciones dé igual.
- **«Listo» del conciliador (nota de CTA-13):** la frase «Tu deuda en Yala» la trae el PR 1803, que reescribe esa pantalla; aquí solo se arregla la barra.
