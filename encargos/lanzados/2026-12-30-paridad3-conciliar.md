Yala
# Conciliar: cuotas, cierre y lectura de fotos y archivos con contraseña en la web
---
card: YAL-868
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-plan-gratis
toca: webapp/src/client/app/Conciliador.tsx, webapp/src/client/app/conciliadorMotor.ts, webapp/src/client/i18n/areas/conciliador.ts, webapp/src/worker/conciliador.ts, webapp/supabase/web6_01_escritura_personal.sql, webapp/src/client/app/estadoDeCuentaPdf.ts, webapp/test/paridad3-conciliar/, tickets/backlog/2026-12-29-paridad-conciliar-cuotas-y-cierre-1.md, tickets/done/2026-12-29-paridad-conciliar-cuotas-y-cierre-1.md, tickets/backlog/2026-12-29-paridad-conciliar-cuotas-y-cierre-2.md, tickets/done/2026-12-29-paridad-conciliar-cuotas-y-cierre-2.md, tickets/backlog/2026-12-29-paridad-conciliar-lectura.md, tickets/done/2026-12-29-paridad-conciliar-lectura.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Aplicar en la web las mismas reglas del plan gratis». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-conciliar-cuotas-y-cierre-1.md` — **Conciliar: cuotas y cierre (1 de 2)**. Reconoce una compra en cuotas, deja editar antes de registrar y ajusta el saldo al final. (CTA-03, CTA-05)
   - `tickets/backlog/2026-12-29-paridad-conciliar-cuotas-y-cierre-2.md` — **Conciliar: cuotas y cierre (2 de 2)**. Reconoce una compra en cuotas, deja editar antes de registrar y ajusta el saldo al final. (CTA-06, CTA-07, CTA-08)
   - `tickets/backlog/2026-12-29-paridad-conciliar-lectura.md` — **Conciliar: fotos y archivos con contraseña**. Acepta fotos, PDF escaneados y con contraseña. (CTA-09, CTA-10, CTA-17)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-conciliar/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-868` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-868.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (modo semi): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Un PR o varios?** → Uno, con los tres tickets.
Por qué: lo pide el encargo y las siete diferencias viven en la misma hoja y el mismo motor. Alternativa descartada: partir por ticket, que haría chocar tres ramas en `Conciliador.tsx`.

**D2 · ¿Desde dónde se parte?** → Desde `2.4` con la rama de Yala IA (#1802) mezclada.
Por qué: las fotos usan el permiso de IA que trae ese PR. Alternativa descartada: escribir otro permiso aquí, que quedaría duplicado.

**D3 · ¿Qué necesita SQL?** → Solo «A la Bandeja»: `web9_21_paridad_conciliar.sql`, con rollback y prueba. Convertir a cuotas y mover van por `web_upsert_tx_item` (web6_01), y «Ajustar» por `web_import_special` (web9_03), el único camino que admite un ajuste con la fecha del cierre.
Por qué: ninguna función de la web crea un pendiente con origen «Estado de cuenta». Sin el SQL aplicado, el botón no sale y lo demás funciona. Alternativa descartada: una función única para todo el cierre, que obligaría a esperar el SQL para registrar.

**D4 · ¿Quién apunta los intereses de una compra pasada a cuotas?** → El iPhone, al bajar el cambio, como ya hace con las cuotas creadas en la web.
Por qué: `InteresCuotasService` es el único dueño de esos registros y es idempotente. Alternativa descartada: escribirlos también en la web, con riesgo de duplicarlos. La web lo avisa al terminar.

**D5 · ¿Por dónde se leen las fotos y el PDF escaneado?** → Por `statement.read`, la tarea que ya usa el iPhone, añadida a las que la web puede pedir al gateway; con el permiso de captura y su cupo de lecturas.
Por qué: es la que lee la tabla de cuotas y admite documentos largos. Alternativa descartada: `photo.extract`, que corta en 4.000 tokens y no trae cuotas.

**D6 · ¿Y si el PDF escaneado trae un formato que el navegador no dibuja (fax CCITT, JBIG2, JPEG 2000)?** → Se dice y se ofrece subir fotos.
Por qué: descifrarlos pide una librería grande. Alternativa descartada: añadir pdf.js solo para eso.

**D7 · ¿Cómo se abre el PDF con contraseña?** → En el navegador, sin dependencias: RC4 y AES, revisiones 2 a 6. La contraseña no se guarda ni se envía.
Por qué: lo pide el ticket y cubre lo que emiten los bancos. Alternativa descartada: mandar el archivo a un servidor.

**D8 · CTA-17, el máximo de páginas** → Se queda distinto: 60 en la web con lectura local; 10 cuando lee la IA, como en el iPhone.
Por qué: el tope del iPhone existe por el costo de la IA y la lectura local no cuesta. Cada camino explica su privacidad. Alternativa descartada: bajar la web a 10.
