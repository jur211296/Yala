Yala
# Compras en cuotas en la web: pasar un gasto, interés y saldo inicial
---
card: YAL-916
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad3-pagos-cuotas
toca: webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/registros/MenuDeFila.tsx, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/cuotas-compras.ts, webapp/src/worker/escrituraCuotas.ts, webapp/src/worker/lecturas/cuotasCalculo.ts, webapp/src/worker/lecturas/cuotas.ts, webapp/src/worker/escrituraPersonal.ts, webapp/src/worker/rutasEscritura.ts, webapp/supabase/web9_24_paridad_saldo_inicial_cuotas.sql, webapp/supabase/web9_24_paridad_saldo_inicial_cuotas_rollback.sql, webapp/test/paridad3-cuotas-compras/, tickets/backlog/2026-12-29-paridad-cuotas-compras-1.md, tickets/done/2026-12-29-paridad-cuotas-compras-1.md, tickets/backlog/2026-12-29-paridad-cuotas-compras-2.md, tickets/done/2026-12-29-paridad-cuotas-compras-2.md, webapp/src/worker/headers.ts, webapp/test/hardening.test.ts, tickets/backlog/2026-12-30-web-bloquea-su-propio-microfono.md, tickets/done/2026-12-30-web-bloquea-su-propio-microfono.md
---

## Contexto

Continúa YAL-872 (tercera ola de la auditoría de paridad del 29-dic-2026). La primera sesión hizo los pagos planificados (tickets `2026-12-29-paridad-pagos-formulario` y `2026-12-29-paridad-pagos-avisos-logo-y-grupo`) y paró por el tope de compactaciones. De las cuotas **no hay nada escrito en el código**: solo lectura del iPhone, resumida abajo, y un borrador de SQL.

La primera sesión ya terminó y su PR #1810 está mergeado en `2.4`. El material está en `~/Claude/entregas/Yala--paridad3-pagos-cuotas/material/`, tanto en la Mini como en la Max.

Trabajo para la 2.4, con PR a la rama `2.4`.

## Qué se pide

Resolver los siete arreglos de estos dos tickets, con el ejemplo y la prueba de cierre de cada uno:

- `tickets/backlog/2026-12-29-paridad-cuotas-compras-1.md`
  - **PAGO-58:** con intereses, elegir entre escribir la TEA o la cuota del banco; Yala calcula la tasa. Ejemplo: S/ 290 al mes por S/ 3,000 en 12.
  - **PAGO-59:** «Pasar a cuotas» un gasto de tarjeta ya guardado, desde el detalle de Registros. Ejemplo: laptop de S/ 6,000.
  - **PAGO-63:** apuntar y ajustar los intereses también en el servidor al guardar, editar, adelantar o quitar. Ejemplo: compra de octubre de S/ 3,000 en 12 con TEA 45.5 %: los intereses de cortes pasados quedan en Registros y en el saldo.
- `tickets/backlog/2026-12-29-paridad-cuotas-compras-2.md`
  - **PAGO-60:** «Ya iba en cuotas en el banco» o «La paso ahora», con las dos fechas, si el corte de la compra ya cerró. Ejemplo: compra del 5-dic con corte el 10, editada el 29-dic: 5-ene o 5-feb.
  - **PAGO-61:** «Entra en tu corte del 10 ene · la pagas el 5 feb», y el enlace «Poner las fechas de la tarjeta» si faltan.
  - **PAGO-62:** «La última cuota es de S/ 33.34 para cuadrar los céntimos» y la nota de que el interés se apunta aparte. Ejemplo: S/ 100 en 3 sin intereses.
  - **PAGO-65:** pasar a cuotas una parte del saldo inicial de una tarjeta, cambiarla o devolverla al saldo.

Las líneas citadas en los tickets son del árbol `2c7e52e73`: vuelve a medirlas.

## Lo que ya se midió en el iPhone

**Editor de cuotas** (`CompraEnCuotasEditorView.swift`). De 2 a 60 cuotas y de 0 a 3 meses de gracia. La pregunta de PAGO-60 sale solo al convertir o editar un gasto ya guardado cuyo corte cerró; «Ya iba» dice cuántas cuotas corrieron. La frase del corte va bajo la primera cuota, siempre visible. El pie dice la última cuota si difiere en céntimos, «cuenta entera», y la nota del interés si es mayor que 0. «Pasar a cuotas» se ofrece en un gasto negativo de una tarjeta, sin `balanceAdjustmentType`, que no sea de grupo ni transferencia.

**TEA desde la cuota** (`InteresCuotasLogic.teaDesdeCuota`), en este orden: `faltanDatos`; `sinIntereses` si los céntimos de la cuota difieren en 1 o menos de la cuota sin interés; `noAlcanza` si cuota × n ≤ monto; `tcea(...)`; `null` o ≤ 0 es `muyAlta`; si no, `tea`. Al cambiar de TEA a cuota se traslada el dato si el otro campo está vacío. No se guarda con `noAlcanza`, `muyAlta` ni `faltanDatos`. `tcea` ya existe en `webapp/src/worker/lecturas/cuotasCalculo.ts`.

**Intereses apuntados** (`InteresCuotasService.reconciliar`):
- Un registro en la tarjeta el día del corte, negativo, en la divisa de la compra, con su categoría y subcategoría. Nota: «Interés · Laptop, cuota 3 de 12».
- `meta_ref = "cuotaInteres:<created_at en ms>:<k>"`. En la web, un id determinista que salga de ese `meta_ref`.
- Crea lo que falta con fecha de hoy o antes, corrige monto o fecha y borra lo que el plan ya no tiene. Si la compra cambia de tarjeta o divisa, sus intereses se van con ella.
- De dos copias queda la creada antes; con el mismo instante no se borra ninguna. Las cuotas adelantadas no llevan interés. Tolerancia de ±1 ms en la marca.
- No se toca: dos compras en cuotas con el mismo milisegundo; una con cuotas y sin `installment_first_due_date`.
- Plan vacío: sin cuotas, TEA 0 o una cuenta que no es tarjeta. Una compra borrada deja sus intereses.
- Fecha: el corte del ciclo cuyo pago cae en el mismo mes que la cuota; sin días de corte, el día de pago.

**Saldo inicial en cuotas** (`SaldoInicialEnCuotasView.swift`, `TransactionDetailSheet.swift`):
- La parte es un registro `balance_adjustment_type="adjustment"` con `installment_count` (1–60) e `installment_first_due_date`, sin tasa. Misma fecha, categoría, subcategoría y divisa que el saldo inicial, que baja en ese monto.
- Disponible = `max(0, −(saldoInicial + parteActual))`. Monto y cuota van enlazados. «Así queda»: saldo inicial, en cuotas, lo que debes.
- Próxima cuota: por defecto el primer pago abierto desde hoy, con 12 opciones mensuales; sin día de pago, fecha libre.
- `meta_ref` de la parte: `saldoEnCuotas:<cuenta UUID en MAYÚSCULAS>:<clave de 8 caracteres>:<céntimos>`.
- `meta_ref` del saldo inicial: `saldoInicial:<clave>=<céntimos>,…` ordenado, con `v<clave>=1` para las devueltas y `edicion`, `version`, `desempate`. Una clave antigua sin marca es `a<segundos de created_at>`.
- Pasar y cambiar editan la fila del saldo inicial. Devolver la **reemplaza**: id nuevo, mismo `created_at`, `version` = ms de ahora y al menos la anterior + 1, `desempate` aleatorio de 1 a Int32.max; la clave pasa a devueltas y la parte se borra. Sin saldo inicial, la parte pasa a serlo. Devolver pregunta antes. Antes de operar se descuentan las partes pendientes (`completar`).

## Cómo se hace

- **PAGO-59 y 63 no piden SQL nuevo:** `web_personal_check_tx` no prohíbe `meta_ref`, así que van con `web_upsert_tx_item` y `web_delete_tx_item`. Inferido leyendo la función; compruébalo contra el SQL. `web_adelantar_cuotas` ya existe (`web8_02`).
- **PAGO-65 sí:** hay un borrador de `web_split_initial_balance(uuid, jsonb, text)`, **sin probar**, dentro de `~/Claude/entregas/Yala--paridad3-pagos-cuotas/material/borrador-saldo-inicial-en-cuotas.sql` (sección 4, con su requisito de columnas). Escribe juntos el saldo inicial y sus partes y no deja cambiar lo que debe la tarjeta. Va en un SQL propio con rollback y prueba. `web9_23` ya está usado; confirma el siguiente libre en `origin/2.4`, en los PR abiertos y en las otras sesiones. Hoy el siguiente es `web9_24` (`web9_24_paridad_saldo_inicial_cuotas.sql` y su rollback); si al arrancar ya está usado, toma el siguiente libre.
- **No apliques el SQL en ningún entorno**: va en «Despliegue» del PR para Dan. Sin él, la web sigue y solo esa función contesta «aún no está activada».
- **Textos** en 16 idiomas en `webapp/src/client/i18n/areas/cuotas-compras.ts` (archivo nuevo: se da de alta como los demás del área). El generador que toma los textos de la app es `material/gen.py`; `material/pagos_i18n.py` es un ejemplo. Fuentes: `Cuotas24.strings` (`cuotas.primera.*`, `cuotas.yaIba.*`, `cuotas.editor.*`, `cuotas.record.convert`), `InteresCuotas.strings` (`interesCuotas.*`) y `SaldoInicialCuotas.strings` (`saldoCuotas.*`).
- **Pruebas:** `webapp/test/paridad3-cuotas-compras/`. Moldes: `test/paridad2-cuotas/nube.ts` y, para el SQL, `test/paridad3-pagos-cuotas/sql/` (base temporal, casos y las llamadas del Worker de verdad).
- **Capturas:** `material/arnes/` levanta el Worker real con una nube falsa y saca las fotos (`servidor.mts`, `cdp.mjs`, `t1.mjs`). Cambia las rutas en `env.sh`.
- **Diseño:** las pantallas del iPhone, `~/Claude/referencias-ui/README.md` y Mobbin, que el 30-dic no tenía la sesión iniciada en la Mini. Cita las referencias en el PR.
- Siguen vigentes las 12 decisiones de Jürgen del 29-dic (están en el encargo `encargos/lanzados/2026-12-30-paridad3-pagos-cuotas.md` del repo). Aquí tocan dos: el ojo tapa todos los montos (clase `amt-s`) y la conciliación elige el monto del banco.
- Una decisión de producto abierta se pregunta con `preguntar-bot`, con 2 o 3 opciones y recomendación, y se sigue con lo demás.

## Otra tarea del mismo PR: permitir el micrófono en la propia web

Esta tarea es chica e independiente de las cuotas: hazla primero para que quede incluida aunque la sesión tenga que cerrar con un PR parcial.

- **Decisión de Jürgen, 30-dic-2026 a las 10:33 (hora de Lima), decisión 01MB3SBAHMP1G8DR24X07XN4YF:** permitir el micrófono solo a la propia web de Yala, para que «Grabar» funcione en Nuevo registro y en el chat de Yala IA.
- Ticket: `tickets/backlog/2026-12-30-web-bloquea-su-propio-microfono.md`, que dejó la sesión del PR #1807.
- En `webapp/src/worker/headers.ts`, `Permissions-Policy` manda hoy `microphone=()`. Cámbialo a `microphone=(self)`: solo el propio origen de la web de Yala puede pedir el micrófono y el navegador pregunta a cada persona. Los sitios incrustados siguen sin micrófono.
- Añade o ajusta una prueba en `webapp/test/hardening.test.ts` que compruebe `microphone=(self)` y que las demás directivas y cabeceras de seguridad no cambian.
- Comprueba en el navegador, con datos de ejemplo, que «Grabar» pide permiso, graba y lee la nota en Nuevo registro › Voz y en el chat de Yala IA, y que al negar el permiso sale el aviso de hoy. Anota en qué navegadores lo probaste.
- Mueve el ticket a `tickets/done/2026-12-30-web-bloquea-su-propio-microfono.md` con `status: done`, su resolución y la decisión de Jürgen con su fecha.
- En «Despliegue» del PR y en el cierre, anota si hace falta desplegar algo para este cambio (por ejemplo, el Worker de la web). Tú no despliegas: lo despliega Dan después del merge, y la web sale a producción con la 2.4.

## Qué NO hay que tocar

- Los pagos planificados que ya cerró la primera sesión, ni tickets de otras sesiones.
- No cambies qué pasa al tocar una gráfica (resaltar, filtrar o entrar en detalle): eso espera a que Jürgen elija una propuesta de diseño.
- Del micrófono, no cambies las demás cabeceras ni permisos (cámara, ubicación, pagos), ni los encabezados del sitio `Web/`.
- No despliegues nada, no apliques SQL y no modifiques datos reales.

## Cómo se sabe que está bien

- Cada ejemplo da lo mismo en la app y en la web, con pruebas automáticas para lo que calcula o guarda.
- `npm run typecheck` y `npx vitest run` en `webapp/` en verde, y la prueba SQL en «TODO VERDE».
- `webapp/test/hardening.test.ts` pasa y «Grabar» funciona en Nuevo registro › Voz y en el chat de Yala IA.
- Los tres tickets (los dos de cuotas y el del micrófono) en `tickets/done/` con `status: done` y su resolución. Un solo PR a `2.4`, en integración automática, con `Part of YAL-916` y capturas de antes y después en `capturas/`. Commits y PR sin firma de IA.

## Cierre

Deja un solo PR en auto-merge y termina con `/cerrar-total`, sin esperar el CI ni el merge. Commits y PR sin firma de IA. Incluye en el cierre qué despliegues hacen falta. El resumen lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada».

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe todo en un PR?** → Sí: el micrófono y los siete arreglos, en un solo PR, con la parte del saldo inicial al final.
Por qué: comparten la misma hoja y el mismo cálculo, y el encargo pide un solo PR. Alternativa descartada: partir PAGO-65 de entrada; solo se parte si su SQL no queda en verde.

**D2 · ¿Dónde se pasa a cuotas un gasto ya guardado?** → En la fila «Cuotas · Pasar a cuotas» del detalle y en el menú de la fila de Registros, con la misma hoja de «Editar cuotas».
Por qué: es donde está en el iPhone. Alternativa descartada: un botón más bajo el detalle; repite lo que ya dice la fila.

**D3 · ¿Quién apunta los intereses en la web?** → El Worker, justo después de guardar, editar, adelantar o quitar, con las funciones que ya hay (`web_upsert_tx_item`, `web_delete_tx_item`) y la misma marca que el iPhone (`cuotaInteres:<ms>:<k>`).
Por qué: con la misma marca el iPhone los reconoce y no los duplica. Alternativa descartada: una función SQL que lo haga todo junto; obligaría a desplegar SQL para algo que ya se puede hacer.

**D4 · ¿Y si se guarda la compra y falla un interés?** → La compra queda guardada y la web lo dice; guardar otra vez, o abrir el iPhone, apunta los que falten.
Por qué: deshacer las cuotas por un interés sería peor, y la reconciliación se puede repetir. Alternativa descartada: callarlo.

**D5 · ¿Cuándo se pregunta «Ya iba en cuotas en el banco»?** → Solo en un gasto ya guardado cuyo corte (o pago, sin corte) ya cerró, como la app; al pasar a cuotas sale elegida «Ya iba en cuotas en el banco».
Por qué: es la regla y el valor inicial del iPhone. Alternativa descartada: preguntar siempre; con el corte abierto las dos fechas son la misma.

**D6 · ¿Qué número lleva el SQL del saldo inicial?** → `web9_34`: del 24 al 30 y el 33 están en 2.4, y el 31 y el 32 en los PR 1828 y 1832.
Por qué: el `web9_24` del encargo ya es de otra función. Alternativa descartada: reusar un hueco que otro PR ya tiene.

**D7 · ¿Se arregla el borrador del SQL?** → Sí: deja convertir una parte en saldo inicial cuando este se borró y conservar etiquetas y necesidad al reemplazarlo.
Por qué: «Devolver al saldo inicial» del iPhone hace las dos cosas. Alternativa descartada: rechazar ese caso y mandar a la persona al iPhone.

**D8 · ¿Lo que se aprueba en la Bandeja con cuotas también apunta sus intereses?** → No en este PR: sigue apuntándolos el iPhone al abrirse, o la web al editar esas cuotas.
Por qué: el encargo nombra guardar, editar, adelantar y quitar, y `escrituraBandeja` es de otra parte. Alternativa descartada: tocarla sin que se pida. Se anota en «Encontrado».
