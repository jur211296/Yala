Yala
# Aplicar «Solo gastos» en Cuentas, pagos y nuevos registros
---
card: YAL-831
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: Yala/App/Views/Panel/FXPnLCard.swift, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/Cuentas.tsx, webapp/src/client/app/Favoritos.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/Pagos.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/worker/lecturas/cuentas.ts, webapp/src/worker/lecturas/pagos.ts, Yala/App/Views/Panel/PanelView.swift, webapp/test/paridad-solo-gastos/, YalaTests/ParidadSoloGastos/, tickets/backlog/2026-12-29-paridad-solo-gastos-en-toda-la-web-2.md, tickets/done/2026-12-29-paridad-solo-gastos-en-toda-la-web-2.md
---

## Contexto

Escrito el 2026-12-29 10:46 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-solo-gastos-en-toda-la-web-2.md` — **«Solo gastos» vale en toda la web (2 de 2)**. Con «Solo gastos», el Panel, la nota, las cuentas, los pagos y el formulario enseñan solo lo gastado, como en el iPhone. (CTA-24, PAGO-40, NUEVO-23, PANEL-30, CTA-62, BAN-32, AJU-30)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - Con «Solo gastos», la tarjeta de saldo se oculta en los dos.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - PANEL-30: con «Solo gastos» encendido, oculta también en el iPhone la tarjeta de saldo.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-solo-gastos/` y `YalaTests/ParidadSoloGastos/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-831` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

## Paso 0 — decisiones

> Resueltas en autónomo (semi): las recomendaciones se dan por buenas. D8 y D9 se consultaron con el bot. Se discuten en el PR.

**D1 · ¿Sobre qué base?** → Encima del PR 1777 (YAL-827), que ya trae lo gastado por cuenta (`/api/cuentas?gastado=`).
Por qué: es la misma cifra y los mismos archivos. Alternativa descartada: calcularla otra vez y chocar al mergear.

**D2 · ¿Qué enseña la lista de Cuentas?** → Lo gastado en el período del Panel, con el rótulo «Gastado · Este mes», y su detalle abre en ese período.
Por qué: es el ejemplo de CTA-24 y lo que hace la tarjeta de cuenta del iPhone. Alternativa descartada: la lista de Ajustes del iPhone, que no enseña ninguna cifra.

**D3 · ¿Qué queda en el detalle de una cuenta?** → Lo gastado y su curva acumulada, en qué se fue, los gastos más grandes y los últimos registros sin ingresos ni transferencias. Fuera: saldo, estado de cuenta, línea de crédito y «Así se forma tu saldo». El conciliador se queda, como en el iPhone.
Por qué: el modo promete ocultar ingresos, transferencias y saldos. Alternativa descartada: enseñar los ingresos en «Últimos registros», como hace hoy esa hoja del iPhone.

**D4 · ¿Quién decide el modo, el servidor o la página?** → En el detalle de cuenta y en pagos, el servidor, con la preferencia guardada, y lo dice en la respuesta (`solo_gastos`).
Por qué: las cifras y lo que se oculta salen de la misma lectura. Alternativa descartada: filtrar en la página, que dejaría los totales con los ingresos.

**D5 · ¿Y ordenar favoritos con algunos ocultos?** → Se mueven los visibles y los ocultos conservan su puesto.
Por qué: guardar solo la lista visible repetiría posiciones. Alternativa descartada: quitar «Ordenar» en este modo.

**D6 · ¿Cómo avisa «Solo gastos» en Ajustes?** → La explicación bajo el título y una confirmación al encender y al apagar, con los textos de la app.
Por qué: AJU-30 pide lo mismo que el iPhone. Alternativa descartada: solo la explicación.

**D7 · ¿Dónde va la condición de la tarjeta de tipo de cambio del iPhone?** → Dentro de `FXPnLCard`, junto a sus otras condiciones.
Por qué: fuera, cruzar la condición con la hoja abierta la cierra (lo dice su cabecera). Alternativa descartada: un `if` en `PanelView`.

**D8 · ¿Qué pasa con un ingreso que ya existe?** → Contestado por el bot (opción A): se oculta el selector y su tipo no cambia; lo nuevo nace como gasto.
Por qué: pasarlo a gasto contaría un sueldo como gasto. Alternativa descartada: la del iPhone, que lo cambia al abrirlo.

**D9 · ¿«Nuevo pago» ofrece Ingreso?** → Contestado por el bot (opción A): no. El `toca:` se amplía a `PagoDetalle.tsx`.
Por qué: crearías un ingreso que desaparece de la lista. Alternativa descartada: dejarlo en otra card.
