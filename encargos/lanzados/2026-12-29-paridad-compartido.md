Yala
# Respetar en la web los interruptores de Compartido
---
card: YAL-832
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad-solo-gastos, Yala/paridad-panel-ocultar
toca: shared-core/src/logic/balances.ts, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/bandejaMotor.ts, webapp/src/worker/data.ts, webapp/src/worker/escrituraBandeja.ts, webapp/src/worker/escrituraPlanificacion.ts, webapp/src/worker/lecturas/bandeja.ts, webapp/src/worker/lecturas/comparativa.ts, webapp/src/worker/lecturas/cuentas.ts, webapp/src/worker/lecturas/estadisticas.ts, webapp/src/worker/lecturas/panel.ts, webapp/src/worker/lecturas/preferencias.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/lecturas/tendencias.ts, webapp/test/paridad-compartido/, tickets/backlog/2026-12-29-paridad-interruptores-de-compartido.md, tickets/done/2026-12-29-paridad-interruptores-de-compartido.md
---

## Contexto

Escrito el 2026-12-29 10:46 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-interruptores-de-compartido.md` — **Los interruptores de Compartido cuentan igual**. Si dejas los grupos fuera de tus totales en el iPhone, la web también. (PANEL-06, PRE-14, BAN-23)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. Ninguna de las decisiones de producto aprobadas hoy afecta a este encargo.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Este ticket reúne 17 archivos porque los tres interruptores afectan a todas las lecturas de cifras; limítate a sus tres arreglos.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-compartido/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-832` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

Resueltas en autónomo (bypass) el 2026-12-29, con el código de iOS como verdad. Ninguna es vital: todas se deshacen con un `git revert`.

- **D1 · ¿Cabe en una sesión?** → Sí: unas 2 h y unos 20 archivos. Por qué: son tres arreglos sobre un mismo dato. Alternativa descartada: partirlo en tres PR, porque chocarían en `Configurar.tsx` y en las lecturas.
- **D2 · ¿Dónde se aplica cada interruptor?** → Donde lo aplica el iPhone. «Saldo total» quita las cuentas de Grupos del saldo del Panel, la curva de saldo, «Tu dinero hoy» y la cobertura de la nota de salud, salvo que haya cuentas elegidas en el filtro. «Estadísticas» quita los movimientos con gasto o pago de grupo de Resumen, Distribución, Tendencias, Informe, Flujo, «Tu gasto del mes», la nota de salud y «Presupuestos para ti». «Registros» los quita de la lista y de su resumen, junto con la entrada de su recarga. Alternativa descartada: un solo interruptor para todo.
- **D3 · ¿Y los presupuestos?** → No los mueve «Estadísticas»: cada presupuesto tiene el suyo (PRE-14), como en el iPhone. Alternativa descartada: filtrar también ahí; contaría dos veces la misma decisión.
- **D4 · ¿Y el conector de IA (MCP)?** → No cambia. Por qué: su contrato es byte a byte y no conoce preferencias. El filtro vive en las lecturas de la web, y por eso `shared-core` no se toca salvo que haga falta.
- **D5 · Archivos fuera de `toca:`** → Se tocan los que la misma cifra pide (`saludFinanciera`, `sankey`, `ia`, preferencias del cliente, textos), con cambio mínimo. Alternativa descartada: dejar la nota de salud y Flujo sin el interruptor, con cifras que se contradicen en la misma página.
- **D6 · ¿Cómo se guardan desde Ajustes?** → La base solo admite una lista cerrada de claves, así que hace falta una migración (`web9_06`). Se escribe y se prueba en local; no se aplica. Sin ella, la web avisa de que ese ajuste no se pudo guardar.
- **D7 · «Quitar de aquí»** → Como en el iPhone: solo un gasto de grupo pendiente cuyo grupo no te llegó, solo en este navegador y reversible. Si no se pueden leer tus grupos, no se ofrece. Alternativa descartada: borrarlo de la cuenta; se perdería en el teléfono que sí tiene el grupo.
- **D8 · Aviso de repetidos** → La web enseña qué sobra y dice que se quita desde la Bandeja del iPhone. Por qué: la base rechaza a propósito que la web escriba filas de grupo, y abrir esa puerta es de BAN-03 (ola 2). Alternativa descartada: borrar desde la web.
- **D9 · Rama** → El PR 1779 («Solo gastos»), que toca los mismos archivos, entró mientras tanto: el PR sale de `origin/2.4` con él dentro.
- **D10 · La curva de saldo de Estadísticas › Tendencias** → También respeta «Saldo total», aunque el iPhone no lo mira ahí. Por qué: termina en «Tu saldo hoy» y no puede decir 800 junto a un 1,000.
- **D11 · Buscar, exportar y sugerencias** → La búsqueda y «Exportar» desde Registros siguen a la lista visible; las sugerencias al escribir una descripción salen de todo lo guardado, como en la app. Diferencia que queda: el iPhone exporta todo.
- **D12 · Título de la sección en Ajustes** → «Grupos», el nombre que la web usa en su menú. Alternativa descartada: «Visibilidad», el del iPhone, que suelto en Ajustes no dice de qué.
- **D13 · Repetidos** → Se cuentan gastos, no pagos entre miembros: el aviso solo informa.
- **D14 · Archivos fuera de `toca:` al final** → `Shell.tsx`, `api.ts`, `client/app/preferencias.ts`, `bandeja.css`, `rutas.ts`, `ia.ts`, lecturas `cambio`, `saludFinanciera` y `sankey`, `estadisticas/DetalleCategoria.tsx`; nuevos `lecturas/compartido.ts`, `lecturas/bandejaRepetidos.ts`, `bandejaDeGrupos.ts`, textos `areas/compartido.ts` y `supabase/web9_06*`. De `toca:` no hizo falta `balances.ts`, `bandejaMotor.ts` ni `escrituraBandeja.ts`. Cuatro pruebas existentes se ajustaron solo por el campo, las claves y la lectura nuevas.
