Yala
# Nuevo registro, favoritos y lectura con IA iguales en la web
---
card: YAL-867
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-registros-filtros, Yala/paridad2-captura-boleta, Yala/paridad2-prestamos-banco, Yala/paridad2-yala-ia
toca: webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/Favoritos.tsx, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/apuntar.ts, webapp/src/worker/escrituraMovimientos.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/apuntar/SelectorCategoria.tsx, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/worker/escrituraFavoritos.ts, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/client/i18n/areas/ia.ts, webapp/test/paridad3-nuevo-registro/, tickets/backlog/2026-12-29-paridad-nuevo-registro-campos.md, tickets/done/2026-12-29-paridad-nuevo-registro-campos.md, tickets/backlog/2026-12-29-paridad-nuevo-registro-remates-1.md, tickets/done/2026-12-29-paridad-nuevo-registro-remates-1.md, tickets/backlog/2026-12-29-paridad-nuevo-registro-remates-2.md, tickets/done/2026-12-29-paridad-nuevo-registro-remates-2.md, tickets/backlog/2026-12-29-paridad-nuevo-registro-limites.md, tickets/done/2026-12-29-paridad-nuevo-registro-limites.md, tickets/backlog/2026-12-29-paridad-favoritos.md, tickets/done/2026-12-29-paridad-favoritos.md, tickets/backlog/2026-12-29-paridad-ia-captura-fotos-y-pdf.md, tickets/done/2026-12-29-paridad-ia-captura-fotos-y-pdf.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Registros: los mismos filtros y una búsqueda por campo en la web», «Leer fotos con IA sin perder nada y dividir boletas como en el iPhone», «Crear y administrar préstamos del banco en la web», «Pedir el permiso de Yala IA y apuntar desde el chat en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-nuevo-registro-campos.md` — **Nuevo registro: etiquetas, necesidad y tu parte**. Los campos que hoy solo están en el iPhone. (NUEVO-03, NUEVO-04, NUEVO-06, NUEVO-07, NUEVO-34, NUEVO-08)
   - `tickets/backlog/2026-12-29-paridad-nuevo-registro-remates-1.md` — **Nuevo registro: avisos y atajos (1 de 2)**. Pregunta antes de perder lo escrito, dice qué falta y entiende palabras del día a día. (NUEVO-17, NUEVO-18, NUEVO-16, NUEVO-21)
   - `tickets/backlog/2026-12-29-paridad-nuevo-registro-remates-2.md` — **Nuevo registro: avisos y atajos (2 de 2)**. Pregunta antes de perder lo escrito, dice qué falta y entiende palabras del día a día. (NUEVO-25, NUEVO-28, NUEVO-14, NUEVO-24)
   - `tickets/backlog/2026-12-29-paridad-nuevo-registro-limites.md` — **Nuevo registro: los mismos límites y nombres**. Fechas, hora, monto máximo, largo del texto y rótulos iguales. (NUEVO-19, NUEVO-20, NUEVO-22, NUEVO-27, NUEVO-33, NUEVO-39, CTA-45)
   - `tickets/backlog/2026-12-29-paridad-favoritos.md` — **Favoritos: asistente, orden y montos**. Crear un favorito paso a paso y ordenar y borrar como en el iPhone. (NUEVO-35, NUEVO-37, NUEVO-38)
   - `tickets/backlog/2026-12-29-paridad-ia-captura-fotos-y-pdf.md` — **Leer con IA: varias fotos y PDF**. Varias fotos a la vez, PDF y un fallo que se recupera. (NUEVO-42, NUEVO-46, NUEVO-48, NUEVO-50, NUEVO-51)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-nuevo-registro/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-867` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-867.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en semiautónomo: las recomendaciones se dan por buenas salvo que Jürgen conteste otra cosa. Se discuten en el PR.
> D1 a D3 se le preguntaron por `preguntar-bot` el 30-dic, porque los tickets las dejan abiertas.

**D1 · ¿La web necesita el asistente de favoritos (NUEVO-35)?** → Sí: tipo, categoría, nombre, monto y cuenta, con «Usar
formulario». Por qué: el encargo pide «crear un favorito paso a paso». Descartado: dejar solo el formulario.

**D2 · Ordenar y borrar favoritos (NUEVO-37)** → Se arrastra y se borra desde la lista. Las flechas se quedan: sin ellas no se
puede ordenar con teclado ni con lector de pantalla.

**D3 · Escribir una frase (NUEVO-50)** → Sin cambios: el chat de la web ya registra (PR 1802), como el iPhone. «Escribir» sigue
en Nuevo registro, que es de más, no de menos.

**D4 · ¿Con qué se convierten las páginas de un PDF (NUEVO-42)?** → Con `pdfjs-dist`, cargado solo al elegir un PDF.
Por qué: el estado de cuenta del ejemplo es de texto y hay que pintar la página entera; la contraseña la resuelve en el navegador
y no viaja. Descartado: el lector propio y el del PR 1803, que solo sacan texto o páginas escaneadas.

**D5 · ¿Qué se guarda como borrador y dónde (NUEVO-17)?** → Lo escrito en un registro nuevo, en ese navegador y por persona,
24 horas. En un equipo compartido vive solo en la pestaña. No va a la nube: es lo que hace el iPhone.

**D6 · «Para guardar, falta…» (NUEVO-28)** → «Guardar» sale apagado y la línea dice todo lo que falta. Los avisos de la nube siguen
debajo.

**D7 · Límite del monto (NUEVO-33)** → 999 999 999 en registros, favoritos, cuotas y Bandeja: el mismo tope en todo lo que acaba
en un registro. Los saldos y los límites de cuenta no se tocan.

**D8 · Hora de otro día (NUEVO-19)** → La hora de ahora en tu zona, como el iPhone, también al cambiar la fecha de un registro.
Importar y conciliar siguen a mediodía: ahí no hay un «ahora» que valga.

**D9 · Atajos `#`, `!` y `@` (NUEVO-16)** → Las reglas del iPhone: la última palabra, hasta cinco propuestas, y al elegir se borra lo
escrito desde el símbolo. No en transferencias.

**D10 · «Compartido» en uno nuevo (NUEVO-07)** → Abre el gasto del grupo con lo escrito y no guarda dos veces: el registro
personal lo crea el grupo. Con «Mi parte» sale apagado y dice por qué.

**D11 · SQL** → Ninguno: las funciones de la nube ya aceptan todo lo que se manda.
