Yala
# Yala web: las cifras que contradicen a tu app y las pestañas en blanco (pulido 1 de la auditoría)
---
toca: webapp/src/client/app/cuotas.css, webapp/src/client/app/metas.css, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/SaludFinanciera.tsx, webapp/src/worker/lecturas/tendencias.ts, webapp/src/worker/lecturas/saludFinanciera.ts, webapp/src/worker/lecturas/comparativa.ts, webapp/src/client/i18n/areas/tendencias.ts, webapp/src/client/i18n/areas/salud-financiera.ts, webapp/test/tendencias.test.ts, webapp/test/salud-financiera.test.ts, webapp/test/comparativa.test.ts, tickets/backlog/2026-12-17-web-app-pulido-cifras-y-pestanas.md, tickets/done/2026-12-17-web-app-pulido-cifras-y-pestanas.md
cierre: cierra-sola
esfuerzo: high
card: YAL-558
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 12:30 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó este lote el 17-dic a las 12:20 Lima, en el chat de Frank (decisión t2447s13433), tras la auditoría exhaustiva de la web (`docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md`, PR #1552, card YAL-555). Es el lote de pulido 1 de 8 y **frena producción**. card YAL-558, https://linear.app/yala-pe/issue/YAL-558. Unas 2 h. Es independiente del lote de pulido 2 (`web-app-pulido-bandeja-y-cierres`): sus `toca:` no se cruzan.

## Contexto
Hoy «Saldo» dice S/ 4,910 donde hay S/ 46,946, la hoja de Salud financiera pide pagar lo que ya pagaste y, en el celular, dos de las tres pestañas de Estadísticas no tienen nombre ni ícono. Yala web vive en `webapp/` (Vite + Worker de Cloudflare); lee `webapp/README.md` y el informe de la auditoría. La app de iOS en origin/2.4 (`Yala/`) es la referencia, solo para LEER.

## Qué se pide
- **Pestañas:** `cuotas.css` oculta los íconos de cualquier `.psegs` con tres hijos hasta 480 px, y `app.css` ya ocultaba el nombre de las no elegidas. Limita la regla de Cuotas (y la de `metas.css`) a Planificación.
- **Tendencias › Saldo, también en el Panel:** el saldo vivo de las cuentas, con historial, saldo inicial y transferencias, como `StatisticsViewModel` y `TrendsTabView` (`TrendsTabView.swift:1514`). El neto del período puede seguir, con su nombre propio.
- **Hoja de Salud:** lo pagado se busca en el mes natural y no en el período elegido (`lecturas/saludFinanciera.ts:211,272,315`, como `SaludFinancieraDetalleCargador.swift:111`); «hoy tienes» es el dinero de hoy, sin lo fechado después. Quita el punto doble («2 dic..»).
- **Comparativa › Necesidad:** usa `effectiveNeed` (la puesta a mano manda), como `PivotTableCalculator.swift:310` (`lecturas/comparativa.ts:294`).

## Cómo se sabe que está bien
- A 360, 390 y 480 px, las tres pestañas de Estadísticas se distinguen (con nombre o ícono).
- El último punto de «Saldo» es «Tu saldo hoy», en el Panel y en Tendencias.
- Un alquiler pagado el día 2 no sale vencido en ninguno de los nueve períodos.
- Un gasto «opcional» marcado «esencial» a mano cuenta como esencial en la Comparativa.
- Cada arreglo trae su prueba, que falla sin él. `npm run typecheck`, `npm test` (1,357 pruebas hoy) y `npx vite build` en verde.

## Qué NO hay que tocar
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/`, `YalaUITests/`, `qa/`, `panel/`, `marketing/`: solo lectura. Nunca declares ni toques `Yala/`, `YalaTests/` ni `tickets/` enteros.
- **Ningún SQL en este lote** (`webapp/supabase/` queda intacto: el arreglo de `web5_01` es del lote de pulido 2).
- **Nada de despliegue ni de producción.** Tampoco el despliegue a staging: lo hace Dan.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.

## Pruebas y dispositivos
Sin simulador ni iPhone: la comparación con iOS se hace leyendo el código de origin/2.4. Las capturas salen de la web en local con el servidor de ejemplo.

## Entrega
- Al empezar, crea `tickets/backlog/2026-12-17-web-app-pulido-cifras-y-pestanas.md` (card YAL-558); al cerrar, muévelo a `tickets/done/` con su nota: qué se hizo, capturas y «Decidido sin consultar».
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después: las pestañas de Estadísticas a 360/390/480 px, «Saldo» en Tendencias y Panel, y la hoja de Salud en dos períodos, con capturas reales. El cierre lo enlaza.
- Nota para Dan en el cuerpo del PR y en el cierre: **este lote pide desplegar el Worker a staging; no trae SQL.**
- Cierra la card con `tablero cerrar YAL-558 …` (mira `tablero cerrar --help`). Si sale «ATASCADA ·», no muevas la card a mano: corre `tablero-desfase --reparar`.

## Reglas de la sesión (comunes a los lotes de pulido de Yala web)
- Base `origin/2.4`. Rama y PR en auto-merge. **Solo lectura:** ningún lote escribe en la sincronización ni añade operaciones de escritura.
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/` y `qa/` se leen y se importan; no se cambian. Un cálculo que falte se porta en `webapp/src/worker/lecturas/`.
- **Paridad con la app:** los casos salen de los tests de Swift citados, con los mismos números. Si una cifra no se puede igualar, se dice en el PR.
- Textos en los 16 idiomas, con el vocabulario de la app: busca la clave en `Yala/**/*.lproj` antes de inventar un texto. Sin dependencias nuevas.
- Cada pantalla tocada conserva vacío, carga y error con «Reintentar», y se mira en claro y oscuro a 390, 820 y 1280 px. Importes y textos buscados nunca van en la dirección ni en el título de la pestaña.
- Trae la prueba que falla sin el arreglo y pasa con él.
- Verifica en local con `npm run typecheck`, `npm test` y `npx vite build` en `webapp/`. El trabajo `webapp` del CI no es requisito para mergear.
- Capturas con el servidor de ejemplo de `docs/web-app/parecida-a-la-app/herramientas/`, copiado al scratchpad (fuera del `toca:`, no se commitea ahí). Sin simulador, sin iPhone y sin cuentas reales.
- Diseño: no inventes pantallas ni estilos nuevos. Si hace falta una referencia visual, usa **Mobbin** (conector mobbin) y deja lo que no esté decidido como propuesta en el artifact.
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. El despliegue del Worker y el SQL los hace Dan; tú dejas el cambio listo y la nota para él en el cuerpo del PR y en el cierre.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero (API de pago, créditos de uso) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice la card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en origin/2.4, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of YAL-558`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con /cerrar-total.
