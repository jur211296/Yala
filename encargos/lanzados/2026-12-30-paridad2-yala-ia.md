Yala
# Pedir el permiso de Yala IA y apuntar desde el chat en la web
---
card: YAL-861
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/ChatIA.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/client/app/panel/InsightsIA.tsx, webapp/src/client/i18n/areas/ia.ts, webapp/src/client/i18n/areas/reportes.ts, webapp/src/worker/ia.ts, webapp/test/paridad2-yala-ia/, tickets/backlog/2026-12-29-paridad-yala-ia-permiso-1.md, tickets/done/2026-12-29-paridad-yala-ia-permiso-1.md, tickets/backlog/2026-12-29-paridad-yala-ia-permiso-2.md, tickets/done/2026-12-29-paridad-yala-ia-permiso-2.md, tickets/backlog/2026-12-29-paridad-yala-ia-registrar-1.md, tickets/done/2026-12-29-paridad-yala-ia-registrar-1.md, tickets/backlog/2026-12-29-paridad-yala-ia-registrar-2.md, tickets/done/2026-12-29-paridad-yala-ia-registrar-2.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-yala-ia-permiso-1.md` — **Yala IA: el mismo permiso y el mismo tono (1 de 2)**. Si quitas el permiso en el iPhone, la web también lo respeta. (BAN-07, BAN-44)
   - `tickets/backlog/2026-12-29-paridad-yala-ia-permiso-2.md` — **Yala IA: el mismo permiso y el mismo tono (2 de 2)**. Si quitas el permiso en el iPhone, la web también lo respeta. (AJU-20, BAN-43, BAN-49, BAN-50, EST-74)
   - `tickets/backlog/2026-12-29-paridad-yala-ia-registrar-1.md` — **Yala IA: apuntar y crear desde el chat (1 de 2)**. «Almuerzo 25» deja una tarjeta lista para guardar, como en el iPhone. (BAN-08, BAN-41)
   - `tickets/backlog/2026-12-29-paridad-yala-ia-registrar-2.md` — **Yala IA: apuntar y crear desde el chat (2 de 2)**. «Almuerzo 25» deja una tarjeta lista para guardar, como en el iPhone. (BAN-42, BAN-46, BAN-45)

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

   En este encargo aplican directamente: La web pide permiso antes de usar Yala IA, con el mismo permiso guardado en la cuenta.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_07` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-yala-ia/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-861` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-861.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Dónde vive el permiso?** → En `user_preferences` de la cuenta, con las mismas claves de la app (voz y foto, chat,
Estadísticas y «datos completos» del chat). El Worker lo comprueba antes de cada llamada a la IA y, si no puede leerlo, no llama.
Por qué: es la decisión 1 de Jürgen, y un permiso que solo mira la página se salta con recargar. Descartado: guardarlo en el
navegador, porque quitarlo en el iPhone no llegaría.

**D2 · ¿Se toca la app?** → Sí, lo mínimo: un canal propio que sube y baja el permiso solo con la cuenta en la nube. Hoy la app lo
guarda en el teléfono, así que sin esto la prueba de cierre de BAN-07 no puede pasar. No entra en `PrefSyncKey`: iría también a
iCloud, y la regla del repo lo prohíbe.

**D3 · ¿Qué pasa si el iPhone y la cuenta no dicen lo mismo la primera vez?** → Gana el «no». Después, gana el último cambio.
Por qué: un segundo teléfono no puede volver a encender un permiso que la persona quitó.

**D4 · Permiso del chat en la web** → Una sola pregunta que concede el chat y la lectura completa, porque la web siempre va por ahí.

**D5 · Cuentas «solo Grupos»** → Su permiso para leer una boleta vive en ese navegador: no tienen preferencias en la nube.

**D6 · ¿Cómo se reconoce «apuntar» y «crear»?** → «Crear» y los casos claros de «apuntar», con las reglas del iPhone en la página,
sin gastar pregunta; lo dudoso lo decide el modelo en la misma llamada del chat. Descartado: una tarea nueva en el gateway, que
está fuera de `toca` y pediría desplegarlo antes.

**D7 · Preguntas que quedan** → Las cuenta la página por cuenta y día, como hace el iPhone; el límite del servidor manda.

**D8 · SQL** → `web9_20_permiso_yala_ia`, con función propia. Sin aplicarlo, la web carga igual y dice que el permiso no se pudo guardar.
