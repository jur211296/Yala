Yala
# Igualar límites, avisos y días de los presupuestos en la web
---
card: YAL-826
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: shared-core/src/logic/limitePresupuesto.ts, shared-core/src/logic/budgets.ts, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/Presupuestos.tsx, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/ia.ts, webapp/src/worker/lecturas/presupuestos.ts, webapp/src/worker/lecturas/saludFinanciera.ts, webapp/test/ia/insights.test.ts, webapp/src/client/app/panel/Tarjetas.tsx, webapp/test/paridad-presupuestos/, tickets/backlog/2026-12-29-paridad-presupuestos-limite-por-regla.md, tickets/done/2026-12-29-paridad-presupuestos-limite-por-regla.md, tickets/backlog/2026-12-29-paridad-presupuestos-estados-y-dias-1.md, tickets/done/2026-12-29-paridad-presupuestos-estados-y-dias-1.md, tickets/backlog/2026-12-29-paridad-presupuestos-estados-y-dias-2.md, tickets/done/2026-12-29-paridad-presupuestos-estados-y-dias-2.md
---

## Contexto

Escrito el 2026-12-29 10:45 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-presupuestos-limite-por-regla.md` — **Presupuestos: el límite según lo que ganas o gastas**. La web calcula el mismo límite que el iPhone, y se puede poner, cambiar y quitar. (PRE-04, PRE-05, BAN-06, PRE-17)
   - `tickets/backlog/2026-12-29-paridad-presupuestos-estados-y-dias-1.md` — **Presupuestos: los mismos avisos y los mismos días (1 de 2)**. «En el límite» desde el 80 %, «Llegaste al límite» al 100 % justo y los días que quedan contando hoy. (PRE-03, PRE-01, PRE-02, PRE-23, PRE-26)
   - `tickets/backlog/2026-12-29-paridad-presupuestos-estados-y-dias-2.md` — **Presupuestos: los mismos avisos y los mismos días (2 de 2)**. «En el límite» desde el 80 %, «Llegaste al límite» al 100 % justo y los días que quedan contando hoy. (PRE-27, PRE-28, PRE-38, PRE-25)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - Los límites del plan gratis valen también en la web.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si necesitas un módulo nuevo para el límite por regla, usa `shared-core/src/logic/limitePresupuesto.ts`; también puedes dejar el cálculo en `shared-core/src/logic/budgets.ts`.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-presupuestos/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-826` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

**Decidido sin consultar a Jürgen (lo contestó el bot de Frank, opción recomendada, 29-dic-2026)**

- Color de «Te pasaste» (PRE-26): rosa también en la web, solo en lo que te pasaste; ámbar para «En el límite» y «Llegaste al límite».
- Tarjeta del Panel (PRE-38): 5 favoritos como mucho; sin favoritos, los 2 más gastados.

**Asumido por la sesión (menor y reversible)**

- El límite por regla se calcula en el servidor de la web: la cuenta en `shared-core/src/logic/limitePresupuesto.ts` y la lectura en
  `webapp/src/worker/lecturas/limitePorRegla.ts`, con la detección de ingresos fijos que ya estaba portada para el Flujo de caja.
- El conector de Claude y Yala IA cambian en estados y días (es el mismo núcleo), pero siguen con el monto escrito como límite.
- El último día se dice «1 día», como la app, y no «Último día».
- A un presupuesto con regla no se le propone otro límite: cambiar el monto escrito no mueve su límite.
- La propuesta del detalle usa la cifra calculada, sin llamar a la IA. Con Pro se aplica con un toque; sin Pro abre el formulario
  con el monto escrito.
- El formulario no enseña la vista previa del límite antes de guardar.
- Ficheros fuera de `toca:` que hicieron falta: `api.ts`, `SaludFinanciera.tsx`, `flujoCalculo.ts` (solo exporta), `toolCore.ts` (solo la
  descripción), estilos, textos y pruebas. Ninguna otra sesión viva declaraba `flujoCalculo.ts`.
