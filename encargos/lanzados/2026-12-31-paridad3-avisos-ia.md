Yala
# Avisos, horas de silencio y tu IA conectada en la web
---
card: YAL-884
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-perfil-ajustes, Yala/paridad3-presupuestos, Yala/paridad2-yala-ia, Yala/paridad2-ajustes
toca: Yala/App/Logic/Avisos24/Ajustes24.swift, webapp/src/client/app/ajustes/CorreoYAlertas.tsx, webapp/src/client/i18n/areas/correoAlertas.ts, webapp/src/worker/escrituraAlertas.ts, webapp/src/worker/lecturas/alertas.ts, Yala/App/Views/Panel/PanelView.swift, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/panel/InsightsIA.tsx, webapp/src/worker/app.ts, webapp/src/worker/ia.ts, webapp/test/paridad3-avisos-ia/, YalaTests/Paridad3AvisosIa/, tickets/backlog/2026-12-29-paridad-avisos-y-silencio.md, tickets/done/2026-12-29-paridad-avisos-y-silencio.md, tickets/backlog/2026-12-29-paridad-ia-integraciones.md, tickets/done/2026-12-29-paridad-ia-integraciones.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Perfil, temas, tamaño de letra y los mismos nombres en Ajustes de la web», «Presupuestos: crear con alertas, otros meses, asistente y propuestas en la web», «Pedir el permiso de Yala IA y apuntar desde el chat en la web», «Cambiar la moneda y administrar la cuenta desde la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-avisos-y-silencio.md` — **Avisos: la lista nueva y horas de silencio**. La web enseña los mismos interruptores que el iPhone. (AJU-12, AJU-13, BAN-37, BAN-38)
   - `tickets/backlog/2026-12-29-paridad-ia-integraciones.md` — **Tu IA conectada y las guías**. Ver y desconectar Claude, ChatGPT o Grok, con la guía de tu banco. (BAN-47, BAN-51, BAN-52, BAN-54)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-avisos-ia/` y las del iPhone en `YalaTests/Paridad3AvisosIa/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-884` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-884.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué interruptores del iPhone no viajaban a la cuenta?** → Siete: el general, gastos por revisar, tarjetas, préstamos, avisos inteligentes, silencio y sus horas. Pasan a viajar como las demás preferencias, con la subida única de lo que ya estaba cambiado. En el teléfono sigue mandando el App Group, que es lo que lee la extensión.

**D2 · ¿La IA sale sola en la web?** (el ticket dice «decidir») → Sí, solo con Pro y el permiso dado, con los topes del iPhone y una sola llamada por visita. Sin Pro o sin permiso, sigue el botón. El Panel conserva el suyo.
Por qué: es lo que hace la app, y quien no es Pro gastaría su prueba gratis sin pedirlo.

**D3 · ¿Cómo ve la web las IA conectadas?** → Por una entrada privada nueva en el conector (`mcp/`), que solo acepta el token de la web. Está fuera del `toca:`, pero las conexiones viven ahí y el conector rechaza ese token por la ruta que usa el iPhone.
Alternativa descartada: abrir esa ruta pública a otro tipo de token.

**D4 · ¿Qué IA se enseñan?** → Claude, ChatGPT y Grok siempre; cualquier otra que esté conectada (Cursor, una desconocida) también, para poder cortarla.

**D5 · ¿El chat de la web debe dejar borradores?** (BAN-54, «decidir») → Ya apunta con confirmación desde «Pedir el permiso de Yala IA y apuntar desde el chat en la web». No se repite.

**D6 · «Próximo envío» (BAN-38)** → Ya lo hizo YAL-876. Se verificó y no se repite.

**D7 · «Promedio por día de la semana» en «Qué sale en el resumen»** → No se ofrece en la web: ahí no cambiaría nada.

**D8 · SQL** → `web9_32_paridad_avisos`. Función propia, sin tocar las de otros PR. Sin ella la web se lee igual.

**D9 · Base** → Esta rama parte de los PR #1827 y #1828, que tocaban las mismas pantallas y aún no habían entrado.
