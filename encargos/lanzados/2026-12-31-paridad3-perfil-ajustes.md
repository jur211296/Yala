Yala
# Perfil, temas, tamaño de letra y los mismos nombres en Ajustes de la web
---
card: YAL-883
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-navegacion-bienvenida, Yala/paridad3-metas-categorias, Yala/paridad2-ajustes, Yala/paridad2-yala-ia
toca: webapp/src/client/app.css, webapp/src/client/styles.css, webapp/src/client/tema.ts, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/client/app/preferencias.ts, webapp/src/client/app/simbolos.ts, webapp/src/worker/lecturas/preferencias.ts, Yala/App/Views/Profile/PersonalDetailsView.swift, webapp/src/client/i18n/es.ts, webapp/src/client/i18n/areas/preferencias.ts, webapp/src/client/i18n/areas/mascota.ts, webapp/src/client/i18n/areas/ajustes.ts, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/apuntar/SelectorCategoria.tsx, webapp/test/paridad3-perfil-ajustes/, YalaTests/Paridad3PerfilAjustes/, tickets/backlog/2026-12-29-paridad-perfil-y-apariencia-1.md, tickets/done/2026-12-29-paridad-perfil-y-apariencia-1.md, tickets/backlog/2026-12-29-paridad-perfil-y-apariencia-2.md, tickets/done/2026-12-29-paridad-perfil-y-apariencia-2.md, tickets/backlog/2026-12-29-paridad-ajustes-textos-1.md, tickets/done/2026-12-29-paridad-ajustes-textos-1.md, tickets/backlog/2026-12-29-paridad-ajustes-textos-2.md, tickets/done/2026-12-29-paridad-ajustes-textos-2.md
---

## Contexto

Escrito el 2026-12-29 18:55 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la tercera ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

Esta sesión trabaja sobre las mismas pantallas o archivos que «Salud financiera, navegación, el ojo y la primera vez en la web», «Metas y categorías: fechas, íconos, explicaciones y textos», «Cambiar la moneda y administrar la cuenta desde la web», «Pedir el permiso de Yala IA y apuntar desde el chat en la web». Arranca cuando esas sesiones hayan terminado.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-perfil-y-apariencia-1.md` — **Perfil, temas y tamaño de letra (1 de 2)**. Foto, temas, símbolos y la letra del navegador. (AJU-27, AJU-52)
   - `tickets/backlog/2026-12-29-paridad-perfil-y-apariencia-2.md` — **Perfil, temas y tamaño de letra (2 de 2)**. Foto, temas, símbolos y la letra del navegador. (AJU-18, AJU-34, AJU-35, AJU-36, AJU-41)
   - `tickets/backlog/2026-12-29-paridad-ajustes-textos-1.md` — **Ajustes: los mismos nombres y sin notas viejas (1 de 2)**. Fuera las notas de cuando la web era solo de lectura. (AJU-32, AJU-37, AJU-38, AJU-40, AJU-42)
   - `tickets/backlog/2026-12-29-paridad-ajustes-textos-2.md` — **Ajustes: los mismos nombres y sin notas viejas (2 de 2)**. Fuera las notas de cuando la web era solo de lectura. (AJU-43, AJU-49, AJU-50, AJU-51)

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

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad3-perfil-ajustes/` y las del iPhone en `YalaTests/Paridad3PerfilAjustes/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-883` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-883.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿La web sigue el tema del iPhone?** → Sí, mientras en ese navegador no se elija otro. El iPhone sube su tema elegido a la cuenta en una clave propia que solo lee la web; elegir en la web no cambia el teléfono.
Por qué: el ejemplo de cierre es «Con Pro y tema Rosa. App: rosa. Web: rosa». Alternativa descartada: sincronizar el tema en los dos sentidos, que cambiaría también el iPad y el iPhone de quien los tiene distintos.

**D2 · ¿Cómo «lee la web» los interruptores de la Gota y los textos de ayuda, que hoy no salen del teléfono?** → Pasan a viajar en la cuenta como las demás preferencias (`PrefSyncKey`), con la subida única de lo que ya estaba cambiado.
Por qué: AJU-38 pide «leer los de la app» y no hay otra vía. Alternativa descartada: cuatro interruptores solo del navegador, que seguirían distintos.

**D3 · ¿Dónde se guarda la foto del perfil puesta en la web?** → En ese navegador, reducida, y se borra al salir. Lleva el mismo aviso que la app.
Por qué: en la app también se queda en cada aparato; subirla a la cuenta es un dato personal nuevo en el servidor, con política de privacidad detrás. Queda dicho en el cierre por si Jürgen quiere lo otro.

**D4 · ¿Cómo crece la letra con la del navegador?** → La conversión de px a unidades relativas se hace al compilar (`vite.config.ts`), en todas las hojas de estilo y también en los cortes de ancho.
Por qué: cubre también lo que llegue de los PR abiertos y no choca con ellos. Alternativa descartada: reescribir 500 líneas de CSS en 45 archivos.

**D5 · SQL** → `web9_31_paridad_apariencia` (web9_30 lo usa el PR 1825/1827). Función propia, como web9_29. Sin ella, lo que ya hacía la web sigue igual y lo nuevo dice que aún no está disponible.

**D6 · «Abrir el teclado en»** → No se añade: el ticket dice que solo tiene sentido en el celular.

**D7 · «Importe» y «divisa»** → «monto» y «moneda» en `es`, `es-419`, `es-AR` y los textos compartidos. En `es-ES` se conserva «importe» donde la app también lo usa.

**D8 · Tamaño** → Un solo PR, como pide el encargo.
