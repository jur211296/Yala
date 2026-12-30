Yala
# Personas y grupos: abrir, añadir, saldar todo y apuntar con ayuda en la web
---
card: YAL-880
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-grupos-lista, Yala/paridad2-prestamos-personas, Yala/paridad2-cuotas
toca: gateway/src/web/groupsWriter.ts, webapp/src/client/app/GrupoEstadisticas.tsx, webapp/src/client/app/Personas.tsx, webapp/src/worker/lecturas/personas.ts, Yala/App/Views/Groups/GroupDetailView.swift, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/ia.ts, webapp/src/worker/lecturas/grupoEstadisticas.ts, webapp/test/paridad3-personas-grupos/, YalaTests/Paridad3PersonasGrupos/, tickets/backlog/2026-12-29-paridad-personas.md, tickets/done/2026-12-29-paridad-personas.md, tickets/backlog/2026-12-29-paridad-grupos-apuntar-con-ayuda.md, tickets/done/2026-12-29-paridad-grupos-apuntar-con-ayuda.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Grupos: la lista, buscar y los mismos nombres», «Apuntar préstamos con personas desde la web», «Crear y cobrar ventas en cuotas desde la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-personas.md` — **Personas: abrir, añadir y saldar todo**. Abres un gasto desde la persona, la añades sin grupo y saldas todo de una vez. (GRU-45, GRU-46, GRU-49, GRU-50)
   - `tickets/backlog/2026-12-29-paridad-grupos-apuntar-con-ayuda.md` — **Grupos: apuntar por voz, foto o chat**. Las formas rápidas del iPhone y los pagos programados del grupo. (GRU-52, GRU-54, GRU-29, GRU-44)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-personas-grupos/` y las del iPhone en `YalaTests/Paridad3PersonasGrupos/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-880` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-880.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe todo en un PR?** → No: van siete. GRU-52 (apuntar con ayuda y crear el grupo con el asistente) sigue en un encargo de continuación.
Por qué: la sesión pasó el tope de cinco compactaciones (ADR-152 de casa) y lo demás ya estaba completo. Alternativa descartada: seguir hasta los ocho en la misma sesión.

**D2 · ¿Sobre qué base?** → Sobre el PR 1818 (lista de grupos), que toca los mismos archivos.
Por qué: evita resolver dos veces el mismo choque. Alternativa descartada: partir de `2.4` a secas.

**D3 · GRU-29, ¿qué permite un grupo archivado?** → La regla del iPhone: no admite nada nuevo, pero deja corregir, borrar y confirmar lo que ya está.
Por qué: el iPhone ya lo hace y es el ejemplo del ticket. Pide SQL: la base de la web cerraba los archivados (`web_group_fix_guard`, en `web9_28`). Alternativa descartada: bloquear todo en los dos.

**D4 · GRU-49, ¿cómo se apunta «Saldar todo»?** → Un pago por grupo y moneda; si uno falla se quitan los que entraron, y «Deshacer» quita todos.
Por qué: es lo que hace el iPhone. Alternativa descartada: un solo pago global, que no cuadraría en ningún grupo.

**D5 · GRU-46, ¿dónde nace la persona?** → En el servidor, con una función SQL nueva que solo puede llamar la web. Sin ese SQL aplicado, la página lo dice y no se rompe.
Por qué: la función del iPhone no admite el rol de la web. Alternativa descartada: crear un grupo normal de dos.

**D6 · GRU-52 (continuación), ¿qué pantalla apunta con ayuda?** → La de «Dividir una boleta», con una entrada más: escribirlo. Si todo queda claro, va directo al reparto.
Por qué: el iPhone usa el mismo lector para voz, foto y texto. Alternativa descartada: una pantalla nueva con otro reparto.

**D7 · GRU-52 (continuación), ¿quién pagó, si no se dice?** → Tú, y se puede cambiar antes de guardar.
Por qué: igual que en el iPhone; el lector no devuelve quién pagó. Alternativa descartada: preguntarlo siempre.

**D8 · GRU-52 (continuación), crear el grupo con ayuda** → El asistente paso a paso del iPhone, con «Usar formulario».
Por qué: regla de Jürgen del 30-dic-2026 (la web lleva los asistentes del iPhone). Alternativa descartada: solo el formulario.

**D9 · GRU-54, ¿cómo se aprueba el pendiente?** → Desde la Bandeja se abre la misma hoja «Apuntar en el grupo» de Pagos.
Por qué: ese camino ya crea el gasto, avanza la fecha y retira el pendiente. Alternativa descartada: otra ruta que haga lo mismo.

**D10 · GRU-44, ¿qué lleva la descarga completa?** → Los grupos activos, por nombre, de antiguo a reciente y con una sola cabecera.
Por qué: es el archivo del iPhone. Alternativa descartada: un archivo por grupo.
