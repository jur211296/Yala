Yala
# Importar y conciliar en la web sin descuadrar ni duplicar
---
card: YAL-822
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/Importar.tsx, webapp/src/client/app/importarArchivo.ts, webapp/src/worker/importar.ts, Yala/Utils/TransactionCSVImportService.swift, webapp/src/client/app/Conciliador.tsx, webapp/src/client/app/conciliadorMotor.ts, webapp/src/client/i18n/areas/conciliador.ts, webapp/src/worker/conciliador.ts, webapp/test/paridad-importar-conciliar/, YalaTests/ParidadImportarConciliar/, tickets/backlog/2026-12-29-paridad-importar-sin-descuadrar-1.md, tickets/done/2026-12-29-paridad-importar-sin-descuadrar-1.md, tickets/backlog/2026-12-29-paridad-importar-sin-descuadrar-2.md, tickets/done/2026-12-29-paridad-importar-sin-descuadrar-2.md, tickets/backlog/2026-12-29-paridad-conciliar-sin-duplicar-1.md, tickets/done/2026-12-29-paridad-conciliar-sin-duplicar-1.md, tickets/backlog/2026-12-29-paridad-conciliar-sin-duplicar-2.md, tickets/done/2026-12-29-paridad-conciliar-sin-duplicar-2.md
---

## Contexto

Escrito el 2026-12-29 10:45 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 a las 10:37 (hora de Lima) la primera ola de arreglos y las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6). Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-importar-sin-descuadrar-1.md` — **Importar un archivo de Yala sin descuadrar tus cuentas (1 de 2)**. Un archivo exportado del iPhone entra en la web con el mismo resultado: saldo inicial, devoluciones y transferencias. (REG-01, REG-02, REG-03)
   - `tickets/backlog/2026-12-29-paridad-importar-sin-descuadrar-2.md` — **Importar un archivo de Yala sin descuadrar tus cuentas (2 de 2)**. Un archivo exportado del iPhone entra en la web con el mismo resultado: saldo inicial, devoluciones y transferencias. (REG-54, REG-56, REG-60, REG-63)
   - `tickets/backlog/2026-12-29-paridad-conciliar-sin-duplicar-1.md` — **Conciliar no duplica gastos (1 de 2)**. El gasto del viernes que el banco cobra el lunes coincide, y el monto propuesto es el del banco. (CTA-01, CTA-02)
   - `tickets/backlog/2026-12-29-paridad-conciliar-sin-duplicar-2.md` — **Conciliar no duplica gastos (2 de 2)**. El gasto del viernes que el banco cobra el lunes coincide, y el monto propuesto es el del banco. (CTA-04, CTA-14, CTA-15, CTA-16)

   Antes de editar, comprueba en el código actual si algún arreglo ya está hecho; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden directamente a tus arreglos y no contradigas ninguna:

   - Una devolución resta en los gráficos por categoría en los dos lados.
   - La conciliación propone el monto del banco en los dos lados.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - No agregues en el iPhone la función de importar eligiendo columnas: Jürgen la aprobó para una ola posterior.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas en `webapp/test/paridad-importar-conciliar/` y `YalaTests/ParidadImportarConciliar/` y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. Justo antes de abrir el PR, haz un solo rebase sobre `origin/2.4` y verifica el resultado. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución; mueve los tickets después del rebase. Abre un solo PR hacia `2.4` con `Part of YAL-822` en el cuerpo y actívale el auto-merge. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes).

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

Decisiones resueltas antes de escribir código (29-dic-2026). Las líneas citadas en los tickets se volvieron a medir: ningún arreglo estaba hecho.

- **Categoría desconocida (REG-56), respondido:** la fila entra sin categoría y se avisa cuántas son, en el iPhone y en la web. El interruptor «Crear categorías nuevas» del iPhone sigue igual.
- **SQL (REG-01, CTA-14), respondido:** se escribe con su marcha atrás y no se aplica en ningún entorno; lo aplica Dan. Archivo `web9_03_paridad_importar_conciliar.sql` (web9_01 y web9_02 son de otros encargos). Hasta entonces la web deja fuera los ajustes diciéndolo y no aprende nombres.
- **Signo (REG-02):** con la columna `kind` de Yala manda el signo del archivo, como en la app. En un archivo de banco, el tipo pone el signo salvo que la mayoría de sus gastos ya vengan en negativo.
- **Saldo inicial (REG-01):** uno por cuenta, como la app. El mismo ya guardado no se repite; otro distinto no se pisa y se dice. Usa `web_set_initial_balance`, que ya existe.
- **Transferencias (REG-03):** port de `ImportTransferPairingLogic`; las dos patas se guardan juntas con `web_create_transfer`.
- **Moneda (REG-60):** la fila va a una cuenta de su moneda, a la línea de la tarjeta en esa moneda o no entra. Sin columna de cuenta y con varias monedas, se elige una cuenta por moneda.
- **Fechas (REG-63):** el siglo que deja el año en el pasado. El Worker deja de rechazar al importar lo de hace más de 10 años.
- **Conciliar (CTA-01):** port de la liquidación, de los pares posibles, de las respuestas y de deshacer, con los registros de los 5 días de antes del período. Sin la segunda pasada de IA, que en la app lleva su propio permiso.
- **Monto (CTA-02):** el del banco viene elegido. Una transferencia o un gasto de grupo no se pueden corregir desde la web: ahí se queda el de Yala y se explica.
- **Categoría (CTA-04):** obligatoria para registrar, como en la app; la sugerencia sale de los comercios ya registrados y se calcula en el navegador, así el estado de cuenta sigue sin subirse.
