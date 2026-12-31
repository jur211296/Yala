# Yala web (`webapp/`)

La app de Yala en el navegador, como un aparato más de la cuenta en la nube. Plan, maqueta y las 13 decisiones
aprobadas: `docs/web-app/index.html`. Tickets: `tickets/*/yala-web-lote-0-cimientos.md` y `tickets/*/yala-web-lote-1-beta.md`.

**Lote 0 (2.3, solo staging):** entrar con Apple o Google, sesión segura en el servidor y defensa anti-bots.

**Lote 1 (2.3, la beta, solo staging):** Panel, Registros y Bandeja en lectura; «Apuntar», que deja el gasto en la
Bandeja del iPhone; Configurar (cuenta, sesiones web, ocultar montos, idioma, salir); español e inglés; y, en el iPhone
(Yala Dev), Ajustes › Tu cuenta de Yala › «Navegadores conectados» para ver y cerrar las sesiones web.

**Lote 2 (2.3, solo staging):** Estadísticas (Resumen, Distribución y Tendencias) y Pagos planificados (próximos cobros
y suscripciones), en lectura y con las cifras del iPhone; y entrar con el iPhone por código QR, con «Vincular un
navegador» en «Navegadores conectados» (Yala Dev).

**Lote 2b (2.3, solo staging):** lo que faltaba del lote 2 del plan: Presupuestos en lectura, buscar en todo (⌘K),
exportar Registros a CSV, la marca «Pagado» en los próximos cobros y los 16 idiomas de la app.

Staging: <https://yala-web-staging.misty-surf-6866.workers.dev>

**Lote 3 (2.3, solo staging):** Grupos en lectura (lo que te deben y lo que debes, quién le debe a quién, saldos por
persona, gastos y pagos) con las cifras del iPhone; las cuentas «solo Grupos» entran y ven Grupos y Configurar; y los
borradores de la web que el iPhone aún no recogió se editan o se descartan desde la Bandeja. Y, con la opción A que eligió
Jürgen el 14-nov, la web **escribe** en Grupos: nuevo gasto con reparto igual, saldar e invitar por enlace. Sube a
producción junto con toda la web (16-nov, ver «Producción»).

## Cómo funciona

```
Navegador ──cookie HttpOnly──▶ Worker «yala-web-staging» ──▶ Supabase Auth (login social, permiso OAuth)
   (solo pinta)                 · sesión cifrada en KV         ──▶ PostgREST, rol yala_mcp_reader (solo lectura)
                                · lista de sesiones (DO)       ──▶ Turnstile (anti-bots)
iPhone ──Bearer (su sesión)──▶  · shared-core (núcleo)         ──▶ D1 del gateway: cola de borradores (mail_drafts)
                                · lista cerrada de salidas
```

1. **Entrar.** La página pide Turnstile y manda un formulario a `/auth/start`. El Worker verifica el desafío y lleva al
   login de Apple o Google **a través de Supabase** (PKCE). Apple y Google solo ven la vuelta de Supabase, y las
   credenciales web que usan ya existían: el Services ID `pe.yala.app.web` y el cliente web «Yala Web (MCP)».
2. **Vuelta** (`/auth/callback`). Con el código, el Worker abre una sesión NORMAL de Supabase y con ella:
   - comprueba que la cuenta usa la nube (`profiles.kind`; «solo Grupos» no entra hasta el lote 3);
   - pide y aprueba **él solo** el permiso de su cliente OAuth (`GET /oauth/authorize` da el `authorization_id` sin
     navegador), así que no pasa por la Site URL de Supabase, que en staging es la del conector de Claude;
   - canjea el código con su secreto y recibe una sesión que el hook marca `role = yala_mcp_reader`;
   - cierra la sesión normal.
3. **Sesión.** Cookie `__Host-yala-web` (`HttpOnly`, `Secure`, `SameSite=Lax`). En el KV, la clave es el SHA-256 de la
   cookie y los tokens van cifrados con AES-GCM con una clave derivada de la propia cookie: leer el KV no revela nada.
   Dura 30 días sin uso (tope 90). Con «equipo compartido», hasta cerrar el navegador o 30 minutos sin uso.
4. **Salir** (`/auth/logout`). Cierra la sesión de Supabase que llevaba dentro, borra la del KV y la cookie.

Defensas: Turnstile al entrar; límites por IP (`/auth/*`) y por sesión (`/api/*`); `Origin` obligatorio en los POST; CSP
cerrada, `no-store` y `Referrer-Policy: same-origin` en todo (la página incluida: `run_worker_first`); y una lista cerrada de lo que el
Worker puede pedir fuera (`src/worker/egress.ts`). Si la configuración está mal, 503 a todo (`src/worker/config.ts`).

## Lote 1: mirar, apuntar y sesiones

- **Mirar.** `/api/panel`, `/api/registros` y `/api/categorias` llaman a los cálculos del núcleo compartido tal cual
  (`listar_cuentas`, `resumen_periodo`, `buscar_movimientos`, `listar_categorias`): mismas cifras que el conector y que
  la app. `/api/bandeja` lee `inbox_drafts` pendientes (SELECT dado por `supabase/web1_01`). Cada petición comprueba antes
  que la sesión de Supabase sigue viva (`GET /user`): así una sesión cerrada desde el iPhone deja de leer al momento.
- **Apuntar.** `POST /api/borradores` deja la fila en la cola COMÚN de borradores (decisión D9): `mail_drafts` del D1 del
  gateway de staging, con la forma del correo del banco más `source: "web"`, `account_ref` y `subcategory_ref`. El iPhone
  la recoge por `GET /mail/drafts` (también cuando hay sesiones web, no solo con el correo preparado) y la pasa a su
  Bandeja con origen «Automatización» y evidencia «Yala web». Tope: 30 al día por cuenta. El gateway no cambió.
- **Sesiones.** Un Durable Object por cuenta (`SessionIndex`) guarda la lista: navegador, sistema, ciudad aproximada,
  fechas y equipo compartido. No va en el KV porque su `list` es eventual (una sesión recién abierta tardaba hasta un
  minuto en verse). «Cerrar» borra la sesión del KV, su entrada y su sesión de Supabase (`yala_web_close_session`). La
  página pregunta `/api/me` cada 30 s y al volver a la pestaña: una sesión cerrada vuelve a la pantalla de entrar.
- **El iPhone** entra por `/api/dispositivo/*` con el token de su sesión de la nube (`role = authenticated`, sin
  `client_id`). Sin App Attest: solo ve y cierra las sesiones web propias (decisión P9 del ticket).

## Lote 2: estadísticas, pagos y entrar con el iPhone

- **Estadísticas** (`/api/estadisticas?periodo=mes_actual|mes_pasado|anio_actual`): una lectura de movimientos y las
  tres pestañas calculadas por `shared-core/src/logic/stats.ts` con las reglas de las pantallas del iPhone
  (`InsightsCalculator`, `TopSpendingCategoriesCalculator`, `CashFlowCalculator`). Como el iPhone, deja fuera los
  movimientos sin cuenta (el chat y el conector sí los cuentan). Paridad: `mcp/test/golden.test.ts`, con los valores que
  escribe la app (`YalaTests/MCP/MCPAppParityGoldenTests.swift`).
- **Pagos planificados** (`/api/pagos`): los cobros de los próximos 30 días con el calendario del iPhone
  (`ScheduledPaymentDateCalculator`, port en `shared-core/src/logic/schedule.ts`), sin las fechas saltadas, y las
  suscripciones con su equivalente mensual. Desde YAL-823 solo la usan las suscripciones de Estadísticas y los avisos: la
  pantalla de Pagos y la tarjeta del Panel leen `/api/pagos/mes` (`src/worker/lecturas/pagos.ts`), donde «Por pagar» es lo que
  falta del mes con lo vencido dentro, como «Te falta pagar» de la app. Las fechas y la semana son las de la app: los mismos
  ejemplos corren en `test/paridad-pagos/` y en `YalaTests/ParidadPagos/`.
- **Entrar con el iPhone (QR)**: ver la cabecera de `src/worker/pairing.ts`. La web pide un código con Turnstile y queda
  ligada a él por una cookie propia; el iPhone lo lee, enseña el navegador y la ciudad, pide Face ID y lo aprueba con su
  sesión; el Worker pide el permiso de solo lectura de siempre y guarda solo el código de autorización, que sin la cookie
  de ese navegador (PKCE) no sirve. Un Durable Object por código (`QrPairing`), que una alarma vacía al caducar. Límite
  propio para las preguntas del navegador (`RL_QR`).

## Lote 2b: Presupuestos, ⌘K, CSV, «Pagado» y 16 idiomas

- **Presupuestos** (`/api/presupuestos`): `estado_presupuestos` del núcleo tal cual, activos e inactivos (paridad con la
  pantalla del iPhone en `mcp/test/golden.test.ts`). La página los pinta en los tres bloques del iPhone: Excedidos,
  Activos e Inactivos.
- **«Pagado» en los próximos cobros** (`/api/pagos`, `src/worker/paid.ts`): la regla de la lista de Pagos del iPhone
  (`ScheduledPaymentsViewModel.calculatePaymentData` + `ScheduledPaymentPaidStatusHelper`): N movimientos enlazados al
  pago en un mes pagan las N primeras fechas no saltadas de ese mes. Cada cobro trae `pagado`, «Por pagar»
  (`total_gastos`) deja fuera lo pagado y `pagados` los cuenta. Diferencia aceptada: un borrador aprobado cuyo
  movimiento se borró sigue contando en el iPhone y en la web no (el rol de la web no lee
  `inbox_drafts.source_scheduled_payment_ref`).
- **Buscar en todo** (`src/client/app/Busqueda.tsx`): ⌘K / Ctrl+K o la lupa de la barra. Secciones, cuentas, categorías
  y presupuestos se filtran en la página; los registros, con `/api/registros?texto=` y, si se elige un campo, `campo=`
  (`buscarEnCampo.ts`). Un resultado se edita, se duplica y se borra ahí mismo, con las acciones de Registros.
- **El filtro te sigue** (`src/client/app/filtrosCompartidos.ts`, YAL-864): el período y los filtros que se eligen en el Panel, en
  Registros, en Estadísticas o en la Comparativa de Reportes se aplican al entrar en las otras por el menú. Lo que trae una gráfica,
  un enlace o la búsqueda no se comparte. Una pantalla nueva con filtros entra en `SUYOS`.
- **Atajos** (`src/client/app/atajos.ts`): ⌘K busca, ⌘Z deshace mientras se ve su aviso y, con la tecla sola, N nuevo registro, G
  gasto de grupo, I Yala IA, E editar, 1 a 9 secciones y «,» Ajustes. Editar, deshacer y el gasto del grupo abierto pulsan el
  botón con ese `data-atajo`: un aviso nuevo con «Deshacer» lo lleva.
- **Exportar** (`src/client/app/registros/HojaExportar.tsx`, `csv.ts`, `xlsx.ts`): el archivo del iPhone, en Excel o CSV. La hoja abre en
  «Todo», dice cuántos registros salen (`/api/registros?exportar=1&contar=1`) y los pide de 200 en 200, sin tope. Con `exportar=1` entran
  también las cuentas excluidas de estadísticas y lo de grupos que Registros esconde. «Incluir mis grupos» baja un CSV aparte.
- **Importar** (`src/client/app/Importar.tsx`, `importarArchivo.ts`, `importar/`): crea las cuentas y categorías que faltan, guarda de 25 en 25
  y se puede deshacer 24 horas; los ids quedan en este navegador (`importar/apunte.ts`). «Empieza con tu último mes»
  (`importar/UltimoMes.tsx`) lee el estado de cuenta del banco al terminar el alta o mientras no haya registros.
- **Idiomas** (`src/client/i18n.ts` + `src/client/i18n/<código>.ts`): los 16 de la app. El español es el contrato
  (`Texts`); es-AR, es-ES y en-GB son parches sobre su base; es-419 = es y pt = pt-BR, como en la app. `main.tsx` carga
  el idioma antes de importar la página, así que el navegador solo baja el suyo. `test/idiomas.test.ts` repasa los 16:
  todas las claves, nada sin traducir y ninguno de los nombres de sitio que retiró la decisión 51 de 2.3 (las listas de
  `YalaTests/DosNombresDeSitioTests.swift`).

## Lote 3: Grupos

- **De dónde salen las filas.** Ocho columnas de Grupos están cifradas y la llave (`GROUPS_ENC_KEY`) solo vive en el
  gateway. La web la pide por un *service binding* (`GATEWAY_GROUPS` → entrada `WebGroupsReader` del gateway de
  staging, `gateway/src/web/groupsReader.ts`): no sale a internet ni tiene ruta pública, y la llave no viaja. La entrada
  solo acepta tokens de la web (`yala_web`, o `yala_mcp_reader` de antes de web3_02; el del iPhone por ahí se saltaría
  App Attest), lee con los cinco RPC lectores `groups_pull_rows_*` y solo está encendida con `WEB_GROUPS_READER = "on"`
  (staging y, desde el 16-nov, producción).
- **Quién puede leer qué** lo decide la RLS de `supabase/web3_01_grupos_lectura.sql`: SELECT de las cinco tablas de
  Grupos para `yala_mcp_reader` solo si el token es del cliente de la web (`yala_is_web_reader()`) y la persona es
  miembro. El conector de Claude, que comparte el rol, no gana nada. Ninguna escritura.
- **Saldos:** `shared-core/src/logic/groupBalances.ts`, port de `GroupBalanceService` con paridad contra la app
  (`mcp/test/groups-parity.test.ts` ← `YalaTests/MCP/WebGroupsParityGoldenTests.swift`). Con «una sola moneda», la tasa
  de hoy de las filas de la persona (o la tabla estática si no tiene): la app usa la última de su almacén, así que una
  tasa de otro día puede dar otro céntimo.
- **Como la lista del iPhone:** los grupos archivados salen al final con su marca y no suman al resumen ni a los pagos
  por confirmar; con «una sola moneda», los saldos por persona también se consolidan (`shownBalances`); y el nombre de
  quien borró su cuenta (`__deleted_user__`) lo traduce la página («Usuario eliminado»).
- **Lo que no cabe se dice:** más de 50 grupos, o un grupo con más de 5.000 filas en alguna tabla, marcan `incompleto` y
  la página lo avisa en vez de enseñar saldos cortados en silencio. Un gateway que no lee es un 503 que se devuelve (no
  se lanza), para que la sesión renovada se guarde igual.
- **Rutas:** `/api/grupos` (resumen y tarjetas, como mucho 50 grupos, los más recientes primero) y
  `/api/grupos/detalle?id=` (solo ese grupo). Con los 50 grupos de prueba de A, la lista tarda unos 6 s: cada grupo son
  cinco lecturas y un Worker abre seis conexiones a la vez. El detalle, ~1 s.
- **«Solo Grupos»:** la sesión lo apunta al entrar (`soloGrupos`, `session.ts`), `/api/me` lo dice y lo de la nube
  completa responde 409 `solo_grupos`. Entrar con el iPhone por QR sigue siendo solo para la nube completa.
- **Borradores:** `POST /api/borradores/editar` y `/descartar`, solo los de la propia cuenta con `source = web` dentro
  de la caducidad de la cola. Se edita en sitio (mismo `id`: el iPhone deduplica por él). Si ya no está, 409
  `recogido`. Ventana aceptada: si el iPhone ya lo bajó y aún no lo confirmó, le llega la versión que bajó.

## Lote 3: escribir en Grupos (opción A, 14-nov)

La pregunta era cómo pasa la web la puerta de App Attest de Grupos, que un navegador no puede dar. Jürgen eligió la A:
un permiso propio de la web, por el gateway, solo en staging hasta una revisión. Lo que sustituye a App Attest:

- **Rol propio, `yala_web`** (`supabase/web3_02_grupos_escritura.sql`). El hook de token se lo da a los tokens de la
  web; hereda todo lo que lee `yala_mcp_reader` y solo añade EXECUTE de tres funciones: `web_add_group_expense`,
  `web_add_group_settlement` y `create_group_invite`. Ningún permiso de tabla. El conector de Claude sigue en `yala_mcp_reader`, sin escribir.
- **Lista cerrada en la base:** una función SECURITY DEFINER por operación, y cada llamada es una transacción (todo o
  nada). `web_add_group_expense` solo deja crear un gasto NUEVO con todas sus cuotas: cuotas de ese gasto, de miembros
  activos, que suman su importe, sin saldo inicial. `web_add_group_settlement`, un pago NUEVO entre dos miembros activos.
  Las dos exigen miembro activo de un grupo vivo y no archivado, y un id **nuevo en todos los grupos**: el iPhone busca
  gastos y pagos solo por id, así que un id repetido en otro grupo movería esa fila de grupo en los teléfonos (lo cazó
  la revisión adversarial). Ya existente en este grupo = reenvío (`exists`, no toca nada). Por dentro, `apply_group_delta`,
  la misma función que el iPhone. Van como funciones del dueño porque `auth` es de `supabase_admin` y no deja dar USAGE
  a un rol nuevo (medido: «permission denied for schema auth»).
- **Lista cerrada en el gateway:** la entrada interna `WebGroupsWriter` (`gateway/src/web/groupsWriter.ts`, binding
  `GATEWAY_GROUPS_WRITER`, `WEB_GROUPS_WRITER = "on"` en staging y producción) tiene tres operaciones y arma ella los deltas:
  nuevo gasto con reparto igual (`shared-core/src/logic/groupSplit.ts`, paridad con `GroupSplitCalculator`), apuntar un
  pago (confirmado si lo apunta quien paga o quien recibe; si no, pendiente, como `SettlementSaldar23Logic`) y crear un
  enlace con el formato de la app (7 días, 20 usos). Valida miembros activos, divisas que el grupo ya usa, céntimos y
  fechas. Los demás miembros reciben el aviso push de siempre.
- **Administrar un grupo (YAL-878, `web9_27`):** eliminarlo, dejárselo a otra persona, administradores, saldos iniciales, entrar con
  una invitación y los ajustes de deudas, reparto y presupuesto. Quién puede cada cosa lo decide la base; `groupsAdmin.ts` copia
  la regla para no ofrecer lo que se negaría. Sin ese SQL, lo nuevo responde `escritura_apagada`. «Invitar» devuelve el enlace
  vigente (al menos un día y un uso por delante) antes de crear otro. **Las pantallas van aparte**: hoy solo las rutas.
- **Personas y archivados (YAL-880, `web9_28`):** `POST /api/grupos/persona` añade una persona sin crear un grupo (`web_create_person`,
  sobre `create_person_group`, la del iPhone). Un grupo archivado no admite nada nuevo, pero deja editar y borrar gastos, y borrar y
  confirmar pagos, como en la app: esas cuatro funciones pasan de `web_group_write_guard` a `web_group_fix_guard`, y el detalle trae
  `puedeCorregir` junto a `puedeEscribir`. Sin ese SQL, lo nuevo responde `escritura_apagada` y lo demás sigue igual. «Saldar todo» y
  su «Deshacer» usan `/api/grupos/pago` y `/api/grupos/pago-borrar`, un pago por grupo y moneda. `GET /api/grupos/exportar` da los
  grupos sin archivar para descargarlos en un solo archivo. **Orden de despliegue: SQL, gateway y web.**
- **Quién es quién (15-nov, barrido final de 2.3):** en gastos, cuotas y pagos la app no escribe la `member_key` del
  miembro sino el id local de su iPhone (SHA-256 de `SplitMemberBackend:<grupo>:<clave>`, o `SplitMember:` para claves de
  la era iCloud, en mayúsculas). La web traduce al leer y escribe esa forma (`shared-core/src/logic/groupMemberRef.ts`),
  y la base solo acepta esa (`web_member_ref` en `web3_02`). Con la clave cruda salían «Todo saldado» con deudas,
  miembros «Sin nombre» y, en la app, «? pagó». Paridad con la app: `memberRefs` de `mcp/test/golden/groups-parity.json`.
- **Límite por cuenta:** cubo `webw:<sub>` (300 al día, 20 por minuto), que se aplica también en `observe`.
- **Reintentos:** el id lo pone el formulario al abrirse. Un fallo no deja nada escrito (transacción); un reenvío de lo
  que ya entró devuelve `ya_estaba` sin tocar nada.
- **Tokens de antes de web3_02** llevan `yala_mcp_reader`: leen igual, y al escribir el gateway responde `role`, la ruta
  renueva el token una vez (el hook ya da `yala_web`), repite y guarda la renovación.
- **Rutas:** `POST /api/grupos/gasto`, `/api/grupos/pago` y `/api/grupos/invitar` (mismo origen). El detalle trae
  `puedeEscribir`, `puedeInvitar` (admin, o «miembros pueden invitar») y `divisas`.
- **Los repartos guardados no cambian (YAL-824, 29-dic):** el céntimo que sobra va al primero por nombre, como en la app
  (`ordenDeReparto`; la pantalla te sigue poniendo primero). Editar sin tocar el importe ni quién participa conserva las
  partes y el tipo de reparto. Quien salió del grupo sigue en los gastos en los que participó o que pagó: el gateway y la
  base (`supabase/web9_04_editar_gasto_con_quien_salio.sql`) lo admiten solo en esos. «Menos pagos» desempata por el id de
  la app. **Orden de despliegue: SQL, gateway y web.** Con el gateway de antes, la web nueva dejaría como «exacto» un gasto
  en partes iguales al corregirlo.
- **Queda en el iPhone:** editar o borrar gastos, repartos que no sean iguales, confirmar o rechazar pagos, estrenar una
  divisa en el grupo y todo lo de membresía (aprobar, quitar, salir).

## Registros: editar todo y elegir varios (YAL-849)

- **Qué se puede cambiar de un registro** lo dice su detalle (`edicion` en `/api/registros?id=…&detalle=1`, `edicionDe` en
  `src/worker/lecturas/registros.ts`), con las reglas de `BridgedEditPolicy` de la app, y la base lo vuelve a comprobar
  (`web_record_class`). Una transferencia cambia sus dos patas en una sola operación.
- **Varios a la vez** (`/api/movimientos/varios/ver`, `editar`, `deshacer` y `borrar`, `src/worker/escrituraVarios.ts`): todo o nada, hasta
  1.000 por petición. «Deshacer» devuelve lo de antes solo a lo que nadie cambió después.
- **Borrar espera 5 s** (`src/client/app/borradoAplazado.ts`): lo borrado se esconde al momento, `sin=` lo quita de las cifras y la nube se
  toca al terminar el aviso. Cerrar la pestaña antes no borra nada.
- **Repetidos** (`/api/registros/repetidos`): port de `RecordsDuplicateLogic`. La cuenta cuenta siempre.
- **SQL:** `supabase/web9_09_paridad_registros.sql`; su prueba, `bash test/paridad2-registros/sql/correr.sh`. Sin aplicarla, editar y
  borrar de uno en uno va por web6_01 y lo demás contesta `escritura_apagada`.

## Registros: las devoluciones de un gasto (YAL-929)

- **Unir:** `devolucion_de: <gasto>` en `/api/movimientos/crear`, `editar` y `/api/bandeja/aprobar`. El ingreso toma la categoría del
  gasto. Con `null` al editar, se quita y va a «Reembolsos».
- **Eliminar un gasto:** `devoluciones: "eliminar"` se lleva las suyas; `"soltar"`, o no decirlo, las deja en «Reembolsos».
  `/api/movimientos/devoluciones/ver` dice antes cuántas hay.
- **Seguir al gasto** (otra categoría, eliminado, pasado a ingreso) lo hace la base en `web_personal_apply`, no cada ruta.
- **SQL:** `supabase/web9_35_devoluciones_de_gasto.sql`, después de `devoluciones_2_4`, web6_01, web9_01 y web9_09. Prueba:
  `bash test/devoluciones-e-web-sql/sql/correr.sh`. Cambia dos funciones de web6_01: **si se vuelve a aplicar web6_01, aplicar esta otra
  vez**. Sin ella, solo lo de arriba contesta `escritura_apagada`.

## Registros: duplicar, repetir, pasar a un grupo y partir tu parte (YAL-850)

- **Qué ofrece el menú de un registro** (clic derecho o «⋯») y su detalle: `accionesDe` en `src/client/app/registros/acciones.ts`, port
  de `RecordContextActionLogic` de la app. Lo de un grupo no se duplica, no se repite y no se borra ahí.
- **Hacer recurrente** (`/api/movimientos/recurrente…` y `/vincular`, `src/worker/recurrente.ts`): crea el pago planificado con el
  registro como primer pago, o lo une a uno parecido que ya exista.
- **Pasar a un grupo** (`/api/grupos/registro`): va por el gateway (`moveRecord` de `WebGroupsWriter`) porque escribe en Grupos. El
  registro no se borra ni se copia: queda **enlazado** al gasto del grupo, con su cuenta y su categoría, en una sola transacción.
- **Partir tu parte** (`/api/movimientos/partir…`, `src/worker/partirTuParte.ts`): la receta (`src/worker/recetaDeTuParte.ts`) es
  la misma cadena que escribe el iPhone, con las claves ordenadas y los UUID en mayúsculas. Si cambia el orden, el iPhone la reescribe.
- **SQL:** `supabase/web9_10_paridad_registros_acciones.sql`, después de web9_09; su marcha atrás va antes que la de web9_09. Prueba:
  `bash test/paridad2-registros-acciones/sql/correr.sh`. Sin aplicarla, partir y pasar a un grupo contestan que no están
  disponibles y no escriben nada; duplicar, hacer recurrente y cambiar la categoría no la necesitan.

## Planificación: pagar, saltar y usar el dinero de las metas (YAL-851)

- **Una fecha de un pago** (`/api/pagos/pagar`, `/pagar/deshacer`, `/asociar`, `/soltar` y `/saltar`, `src/worker/escrituraPagos.ts`): las
  reglas de fechas son las de la app y están en `src/worker/pagosFechas.ts` y `src/worker/bandejaPagos.ts`. Si la fecha tiene su pendiente en la
  Bandeja, pagarla lo guarda por el camino de la Bandeja; si no, se crea el registro y se mueve el pago, y si lo segundo falla el registro se retira.
- **Lo que la app hace al abrirse** (pasar de largo lo ya saltado o pagado) lo hace la web antes de pagar (`ponerAlDia`): quien solo usa la
  web no tiene ese arranque.
- **La etiqueta de arriba y a qué fecha van los botones** las da el servidor (`arriba` en `/api/pagos/detalle`, que acepta `mes`).
- **El dinero de una meta** (`/api/metas/usar`, `/salio`, `/tasa` e `/interes`, `src/worker/escrituraMetas.ts`): «Usar» es un gasto con
  `meta_ref = uso:<META>`, que los presupuestos no cuentan. Registrar un interés son varias escrituras: si una falla, se deshacen las anteriores.
- **SQL:** `supabase/web9_12_paridad_pagos.sql`, después de web9_01; crea en la Bandeja el pendiente de un pago que vence hoy. Prueba:
  `bash test/paridad2-pagos-metas/sql/correr.sh`. Sin aplicarla lo demás funciona igual, y ese pendiente lo crea el iPhone al abrirse.
- **Queda en el iPhone:** los pagos de Grupos y los registros de un grupo, que la base no deja enlazar desde la web.

## El plan del flujo de caja: crearlo, cambiarlo y reiniciarlo (YAL-863)

- **Crear** (`/api/flujo-de-caja/propuesta` y `/crear`): propone tus ingresos y gastos de los últimos seis meses. Al guardar, el servidor
  vuelve a armar la propuesta y de la página solo toma qué se eligió, cómo se calcula y los montos fijos.
- **Líneas** (`/linea/agregar`, `/linea/calculo`, `/linea/borrar`; `src/worker/escrituraFlujo.ts`): se escribe lo mismo que escribe la app.
  Un monto a mano vale solo un mes, desde un mes o todos; en otra moneda, todos. Un pago planificado cuenta en una sola línea.
- **Lo no considerado** se abre por subcategoría. «Considerar a futuro» es la preferencia sincronizada `cashFlowFutureExcludedFixed`.
- **Préstamos con personas** (`src/worker/prestamosDelFlujo.ts`, `lecturas/flujoPrestamos.ts`): los importes los da el gateway de Grupos.
  Si no contesta, el flujo sale sin ellos y lo dice. Solo cuentan los que el iPhone ya subió con su marca (YAL-857).
- **Metas y tarjetas** (`lecturas/flujoExtras.ts`) informan: no cambian el cierre.
- **Textos:** `i18n/areas/flujo-plan.ts`, copiados de los `.strings` del iPhone.
- **SQL:** `supabase/web9_19_paridad_flujo.sql`, después de web6_01, web7_03 y web8_04. Prueba:
  `bash test/paridad2-flujo-editar/sql/correr.sh`. Sin aplicarla, el flujo se lee y guardar dice que aún no está activado.

## Tu moneda y tu cuenta, en Ajustes (YAL-859)

- **Moneda principal y secundarias** (`/api/divisas/guardar`, `src/worker/escrituraDivisas.ts`; hojas en `ElegirMoneda.tsx`): solo
  cambia la preferencia. Ningún registro se reescribe: la app y la web reconvierten cada uno con la tasa de su día.
- **Eliminar la cuenta** (`/api/cuenta/eliminar`, `CuentaYala.tsx`) pasa por el gateway (`WebGroupsWriter.deleteAccount`), que tiene la
  llave de los nombres de Grupos y limpia lo que vive en Cloudflare. En la base es una sola transacción: sale de los grupos y borra la
  cuenta, o no hace nada. Si un iPhone está llevando o trayendo los datos, se rechaza. Después se cierran todas las sesiones web.
- **De solo Grupos a Yala completo** (`/api/cuenta/activar-completo`): abre el alta de siempre. Hasta su primer paso nada cambia y
  «Ahora no» devuelve a Grupos (`/api/cuenta/seguir-en-grupos`).
- **Vaciar datos** sigue solo en el iPhone: `tickets/backlog/2026-12-30-web-vaciar-datos.md`.
- **SQL:** `supabase/web9_18_paridad_ajustes.sql`, después de web6_01 y web9_01, con las tablas de Grupos. Prueba:
  `bash test/paridad2-ajustes/sql/correr.sh`. Sin aplicarla, o con el gateway anterior, las secundarias y eliminar la cuenta dicen que no
  están disponibles; cambiar la principal y pasar a Yala completo funcionan.

## Préstamos del banco: crear, terminar y eliminar (YAL-856)

- **Un préstamo** es un pago planificado mensual de gasto con las columnas `loan_*` (`/api/prestamos/guardar`, `/terminar` y `/borrar`,
  `src/worker/escrituraPrestamos.ts`). Lo que debes sale de su próxima fecha, no de sus registros; el cálculo es el de la app y está en
  `src/worker/lecturas/cuotasCalculo.ts`, que usan el servidor y la página.
- **Dos pestañas a la vez:** quien escribe manda la próxima fecha que leyó (`visto`); si ya cambió, la base contesta `conflicto`.
- **Terminar** apunta hoy un gasto por el capital que falta, apaga el préstamo y retira los pendientes de las cuotas que ya no vienen. El
  de una cuota atrasada se queda, como en la app.
- **Eliminar** no borra los registros de las cuotas pagadas.
- **En Planificados** su fila lleva al préstamo de Cuotas. Ahí se paga, se salta y se reanuda.
- **SQL:** `supabase/web9_17_paridad_prestamos.sql`, después de web6_01 y web9_01. Prueba: `bash test/paridad2-prestamos-banco/sql/correr.sh`.
  Sin aplicarla, guardar y terminar dicen que no están disponibles; leer, pagar y eliminar funcionan.

## Préstamos con personas (YAL-857)

«Le presté», «Me prestó», abonar, mover la fecha y recordarle, en la ficha de una persona (`PrestamosPersona.tsx`), como en el iPhone.

- **Qué es.** Un préstamo es un pago del grupo de ustedes dos con `is_loan` y, si la hay, `loan_due_date`; un abono, un pago normal al
  revés, que paga primero el más viejo. El iPhone los sube desde la versión 6 del manifest de Grupos (`GroupsSyncCapability.loansSince`).
- **Escribir** va en dos pasos, porque el pago va cifrado: `/api/grupos/prestamo`, `/api/grupos/pago` y `/api/grupos/prestamo-fecha` por
  el gateway, y `/api/personas/cuenta` deja el dinero en tu cuenta con su marca aprobada (`escrituraPrestamosPersona.ts`). Si el segundo no se
  puede, el préstamo queda y la cuenta la pregunta el iPhone.
- **No es gasto ni ingreso.** `readCtx` da a `shared-core` los pagos que son un préstamo o lo devuelven enteros (`ToolContext.personLoans`,
  `misPrestamos` en `groups.ts`), y `loadGroupAdjustment` los aparta en Estadísticas, Panel, Comparativa, Presupuestos y Flujo de caja.
  Si Grupos no contesta, se aparta todo pago de grupo, como la app sin una lectura buena.
- **El aviso** del día acordado es de cada teléfono: la web no lo programa, y la hoja lo dice.
- **SQL:** `supabase/web9_16_prestamos_personas.sql`, después de `qa/cloud/prestamos_2_4_loan_columns.sql` y web9_13. Prueba:
  `bash test/paridad2-prestamos-personas/sql/correr.sh`. Para mirarlo: `test/paridad2-prestamos-personas/servidor.ts`.

## Ventas en cuotas: crear, cobrar y borrar (YAL-855)

- **Una venta** es un pago planificado de ingreso con las columnas `sale_*` (`/api/ventas/guardar`, `/cobrar` y `/borrar`,
  `src/worker/escrituraVentas.ts`). Lo cobrado es la suma de sus registros y llena las cuotas en orden, como en el iPhone.
- **Dos pestañas a la vez:** quien escribe manda lo cobrado que leyó; si ya cambió, la base contesta `conflicto` y no cobra dos veces.
- **El comprador** es una de tus Personas. Su nombre sale de `/api/grupos`, que es quien lo descifra. Lo que te debe suma en su ficha.
- **El aviso de cada cuota** vive en el iPhone y no se sincroniza: el formulario lo dice.
- **SQL:** `supabase/web9_14_paridad_ventas.sql`, después de web6_01 y web9_01, con las tablas de Grupos. Prueba:
  `bash test/paridad2-cuotas/sql/correr.sh`. Sin aplicarla, guardar, cobrar y borrar dicen que no están disponibles; lo demás funciona.

## «Mi mes»: del día que te pagan al siguiente (YAL-858)

- **El cálculo** es uno, `shared-core/src/logic/payCycle.ts`, port de `CicloDeCobroLogic` de la app: si cambias uno, cambia el otro.
  Los períodos `cobro` y `cobro_pasado` están en `src/worker/lecturas/periodos.ts`; en curso cuentan hasta hoy y se enseñan enteros.
- **Lo que se guarda en la cuenta** son tres preferencias que también lee el iPhone: `cicloDeCobro.dia`,
  `cicloDeCobro.periodoPredeterminado` y `cicloDeCobro.presupuestos`. `defaultPeriod` lleva siempre un período de calendario, el
  parecido, porque una versión que no conoce «Mi mes» abre con él.
- **Presupuestos** pide `?mensual=cobro` para contar los mensuales por «Mi mes». Sin el parámetro van por calendario: así los piden la
  tarjeta del Panel y Yala IA. Un enlace desde una cifra abre Presupuestos en el mes de esa cifra (`urlDePresupuestos`).
- **SQL:** `supabase/web9_15_mi_mes.sql`, después de web9_06. Prueba: `bash test/paridad2-mi-mes/sql/correr.sh`. Sin aplicarla la web usa
  el día que suba el iPhone, y al cambiarlo dice que todavía no se puede guardar.

## Cuentas y tarjetas: orden, diseño y otras divisas (YAL-869)

Lo que la app guarda en tres preferencias sincronizadas, la web lo lee y lo cambia por `web9_24`, que toca solo la cuenta pedida:

- **El orden** (`accountsSortOrderNames`, nombres separados por «|»): `/api/cuentas/orden`. Lo siguen la lista, el Panel y la barra lateral.
- **«Tu dinero hoy»** (`panelMoneyAccountOverrides`): `/api/cuentas/dinero`. Lo que coincide con su tipo no se escribe.
- **El diseño de una tarjeta** (`accountCardDesigns`): `/api/cuentas/diseno`. Las plantillas y los colores son un port de `CardLookLogic` en
  `lecturas/disenoTarjeta.ts`; `diseno.test.ts` y `YalaTests/Paridad3Cuentas/` corren los mismos casos. Solo se guardan 4 dígitos: el número
  entero lo rechazan la página, el Worker y la base.

**Otras divisas** (`escrituraTarjetas.ts`, reglas en `lecturas/lineasDeTarjeta.ts`): añadir, vincular y desvincular van por `web_upsert_account`; las
dos últimas solo escriben el enlace. Una línea no cuenta para el plan gratis. Al archivar una tarjeta con sus líneas, ella va la última; al renombrarla,
primero sus líneas: si algo falla a medias, repetirlo lo termina.

**Sin `web9_24`** todo se lee igual y los tres cambios contestan `escritura_apagada`.

## Estadísticas: filtros, tarjetas por línea y qué enseña el Resumen (YAL-875)

- **Filtros:** la hoja es la de Registros (`HojaFiltros`, sin transferencias, que aquí no cuentan). `filtroDe` (`lecturas/estadisticas.ts`)
  aplica en memoria lo mismo que `condiciones` (`lecturas/registros.ts`) pide a la base: un filtro nuevo va en los dos, y
  `test/paridad3-estadisticas-filtros/` compara sus cifras. Con un filtro puesto la proyección no usa el plan: su clave va en `proyeccion.ts`.
- **«Por tarjeta · Por línea»:** Tendencias trae las dos listas (`por_cuenta` y `por_linea`, `null` sin tarjetas con líneas); la Comparativa
  lo pide con `tarjetas=linea`.
- **Lo que se apagó en el iPhone** (`insightsShow…`, «Personalizar resumen») llega en `Preferencias.resumen` y solo se lee. La app los sube
  desde la 2.4 (`InsightsVisibilityUpload`); con una versión anterior la web lo enseña todo.
- **Los «?»** son `Tarjeta explica={…}` y `useAyuda` (`estadisticas/Piezas.tsx`), con los textos de la app en `i18n/areas/estadisticas-ayudas.ts`.

## Enlaces de Estadísticas y filtros de la Comparativa (YAL-876)

- **La dirección de Estadísticas** lleva pestaña, período, con qué se compara, lado, reparto y filtros (`direccionDeEst` y
  `estadoAlEntrar`, en `estadisticas/tipos.ts`; se llega con `haciaEstadisticas`). El importe y la nota van solo en el historial, que
  manda sobre la dirección. Un filtro admite 1 500 letras en ella (`navegacion.ts`): cortarlo daría otras cifras a quien abre el enlace.
- **La Comparativa** usa la hoja, los chips y el estado compartido de Estadísticas. Una fila abre Registros con los filtros puestos más lo
  suyo (`filtrosDeFila`); con un solo tipo a la vista no hay «Te quedó».
- **El próximo resumen** (`ajustes/proximoEnvio.ts`) es el port de `ReportUpcomingLogic`: si cambia uno, cambia el otro.

## Perfil, temas y letra (YAL-883)

- **Temas** (`src/client/tema.ts`, `app/ajustes/Temas.tsx`): los nueve de la app. La web sigue el del iPhone (`temaDeLaApp`, que solo sube
  él) mientras en ese navegador no se elija otro; elegir aquí no cambia el teléfono. Sin Pro, uno de Pro se ve como Liquid Glass. Un tema
  nuevo: sus variables en `styles.css`, su fondo en `FONDO`, su miniatura en `Temas.tsx` y su nombre en `TEMA_DE_LA_APP`. Encima de un
  relleno `--fill` o `--acc` va `--on-fill`, nunca `#fff`: en Rosa, Teal y Minimalista es negro.
- **La letra sigue a la del navegador.** Las hojas de estilo se escriben en px y `letraRelativa.ts` las pasa a `rem` al compilar, también los
  cortes de ancho (y los de `matchMedia` en el código). Por eso `html` no lleva `font-size`. Se mira con
  `--blink-settings=defaultFontSize=32` en Chrome.
- **La Gota** se enciende por sitios (`gotaVisible("grupos")`), con los interruptores del iPhone. Una Gota nueva en un vacío, en presupuestos y
  estadísticas o en grupos lleva su `sitio`; la IA, la ayuda y la bienvenida no.
- **«Textos de ayuda»** apagado quita los «?» (`useAyuda`, `CifraPrincipal`) y **la línea de promedio** sale en el saldo, en las necesidades por
  mes y, con «Solo gastos», en las barras de gasto (`estadisticas/promedio.ts`), como en la app.
- **La foto del perfil** se queda en el navegador donde se puso (`app/ajustes/foto.ts`) y se borra al salir, como en cada aparato de la app.
- **Los textos** que comparten con la app salen de ella: `python3 scripts/textos_apariencia.py`.
- **SQL:** `supabase/web9_31_paridad_apariencia.sql`, después de web6_01. Prueba: `bash test/paridad3-perfil-ajustes/sql/correr.sh`. Sin ella
  todo se lee igual, la Gota se sigue ocultando en ese navegador y lo demás contesta `escritura_apagada`.

## Avisos, horas de silencio y «Tu IA» (YAL-884)

- **Los avisos son los del iPhone**, con sus grupos y nombres (`app/ajustes/Avisos.tsx`). La web solo los enciende y apaga: quien suena es el
  teléfono. Los siete que vivían en el App Group del iPhone viajan ahora en la cuenta como `avisos24.*` (`AvisosEnLaCuenta.swift`), y las
  horas de silencio como «minuto de inicio-minuto de fin» (`1320-420` = de 22:00 a 7:00). Sin fila en la cuenta, vale lo de fábrica.
- **El editor de alertas** copia al del iPhone: nueva a las 12:00, la hora sigue al día elegido (`cambiosDeAlerta.ts`) y, con «Solo gastos»,
  sin saldo ni ingresos.
- **«Tu IA»** (`app/ajustes/TuIA.tsx`) lista y desconecta las IA conectadas. Las conexiones viven en el Worker de `mcp/`, así que la web se
  las pide por un *service binding* (`MCP_CONNECTIONS` → entrada `WebConnections`). **`mcp/` se despliega antes que la web**: sin esa
  entrada, `wrangler deploy` de la web falla. Sin el binding, la hoja enseña los pasos para conectar y dice que la lista no está disponible.
- **La IA sale sola en Estadísticas** solo con Pro y el permiso dado, con los topes del iPhone (`panel/insightsAuto.ts`, port de
  `StatsAIAutoRefreshLogic`: si cambia uno, cambia el otro). Pide solo las tarjetas; una respuesta vacía no borra las observaciones por
  reglas. Qué partes se ven se elige en «Qué sale en el resumen», con las mismas claves `insightsShow…` de la app.
- **La guía del correo** va por proveedor (`GuiaCorreo.tsx`). Las guías públicas solo están en español; en otro idioma la hoja lo dice.
- **Los textos** salen de la app: `python3 scripts/textos_avisos_ia.py`.
- **SQL:** `supabase/web9_32_paridad_avisos.sql`, después de web3_02 y web6_01. Prueba: `bash test/paridad3-avisos-ia/sql/correr.sh`. Sin ella los
  avisos y el resumen se leen igual, y al cambiarlos la web dice que aún no se puede.

## El Panel: la cifra grande, los filtros y la torta (YAL-881)

- **La cifra grande** («Tu saldo hoy», «Tu dinero hoy» o «Te queda») es la preferencia `cifraGrande.elegida`, la misma del iPhone, y vale en
  el Panel, en la primera cifra del Resumen de Estadísticas y en Registros. Nombres y reglas en `cifraLogica.ts` (port de
  `CifraGrandeLogic`: si cambia uno, cambia el otro); el nombre que abre el menú, en `CifraGrande.tsx`. El saldo y el dinero de un período
  los da `/api/cuentas/cifra`: los de hoy o, si terminó, los del cierre al tipo de cambio de hoy.
- **Filtros:** la hoja de Estadísticas, y sus tarjetas salen de las mismas lecturas. «Solo USD» son los registros en dólares, no las
  cuentas en dólares.
- **La gráfica de Tendencias** es `Curva` (`estadisticas/Tendencias.tsx`), la pieza de Estadísticas: lo que cambie en una cambia en la otra.
- **Distribución** en «Configurar Panel»: cada tarjeta de la web gobierna dos widgets del iPhone, la torta y la lista
  (`WIDGETS_DE_TARJETA`). Una que no se toca conserva lo suyo.
- **Tocar una gráfica, su leyenda o sus filas no hace nada nuevo**, a propósito: espera la propuesta que elija Jürgen (29-dic-2026).
- **SQL:** `supabase/web9_29_paridad_panel_cifra.sql`, después de web6_01. Prueba: `bash test/paridad3-panel-cifra/sql/correr.sh`. Sin
  aplicarla la web respeta lo que suba el iPhone y, al cambiarlo, dice que todavía no está activado; lo demás se guarda.

## Salud financiera: tocar y mejorar (YAL-893)

- **La hoja** (`SaludFinanciera.tsx`) es la de la app (`SaludFinancieraDetalleView`): cada fila lleva a su pantalla y Atrás devuelve la hoja
  abierta. Lo que propone y mira meses atrás se pide al abrirla, en `/api/salud-financiera/mejoras` (`lecturas/saludMejoras.ts`), con
  solo lo que aplica: `presupuesto=<id>` del que peor va, `empezar=1` sin presupuestos y `repetidos=1` sin pagos.
- **El límite que propone** no es el del detalle del presupuesto (`sugerenciaDeLimite.ts`, hasta 6 meses): aquí son los 4 últimos períodos
  completos, y solo si se pasó en 3. Los casos están en `test/paridad3-salud-financiera/casos.json` y los corren la web y el iPhone
  (`YalaTests/Paridad3SaludFinanciera/`), con los colores del anillo y el 2 % de la tarjeta de tipo de cambio.
- **La «X» de la tarjeta de tipo de cambio** (`cierreDeCambio.ts`) se guarda en el navegador, por persona, como en el teléfono.
- **Registros sin cuenta** (`SinCuenta.tsx`): el Panel los cuenta con el lector (`lecturas/sinCuenta.ts`) y la hoja los mueve con
  `POST /api/movimientos/sin-cuenta/ver` y `/mover`. Los de un grupo no entran: qué parte salió de una cuenta tuya solo lo sabe el iPhone.
- **SQL:** `supabase/web9_30_paridad_sin_cuenta.sql`, después de web9_07, de la que usa `web_account_rewrite`. Prueba:
  `bash test/paridad3-salud-financiera/sql/correr.sh`. Sin aplicarla el Panel avisa igual y, al abrir la hoja, dice que todavía no está
  activado.

## La navegación, el ojo y la primera vez (YAL-882)

- **Pestañas y «Más»** (`disposicion.ts`, `Mas.tsx`): qué va abajo (hasta tres entre Panel y «Más»), los dos accesos grandes y el orden de
  las secciones se guardan en el navegador, por persona, como en cada aparato de la app. Los accesos son los de `VistaMasArmado.swift` más
  Bandeja, Yala IA y Buscar. Una pantalla nueva entra en `SECCION`, en `ACCESO` y en `destinoDe`.
- **El «+» del celular** (`BotonMas.tsx`) abre Manual, Voz, Imagen y Yala IA. El modo viaja en la capa del historial (`{ tipo: "nuevo", modo }`).
  En la computadora, Registrar y la N abren directo la hoja.
- **El alta** pregunta además el nombre y para qué se quiere Yala. `/api/onboarding/completar` acepta `nombre` y `solo_gastos` y los guarda
  con `web_apply_pref`, sin SQL nuevo. La tarjeta de crédito nace con lo que se debe en negativo y sin días de corte.
- **Primeros pasos** (`pasos.ts`, `PrimerosPasos.tsx`): los ve quien abre el Panel sin registros, y le siguen hasta que los termina o los
  cierra. Un paso está hecho cuando lo dicen los datos.
- **El ojo** tapa todos los montos también en el iPhone (`AmountPrivacy.swift`). Cada aparato guarda el suyo.

## Núcleo compartido

Los cálculos y el lector de PostgREST viven en `shared-core/` (los usan el conector, el gateway y la web). La web lo
importa por ruta relativa. Ver `shared-core/README.md`.

## Comandos

```bash
npm ci
npm run typecheck
npm test                     # unitarias, sin red
npm run deploy:staging       # build de la página + wrangler deploy
set -a; source ~/Secrets/yala-supabase-test/test-users.env; set +a; npm run test:e2e   # contra staging
```

El e2e del lote 1 apunta borradores de verdad en la cola de staging, con la descripción `e2e-lote1-<marca>`. Después,
se retiran para que no le lleguen al iPhone del usuario de prueba A:

```bash
npx wrangler d1 execute yala-gateway-staging --remote \
  --command "DELETE FROM mail_drafts WHERE json_extract(payload, '$.merchant') LIKE 'e2e-lote1-%'"
```

La ruta `/auth/password` (contraseña) existe **solo en staging**, para el e2e: la niegan la configuración y la lista
cerrada en cualquier otro entorno.

## Supabase staging (escritura del lote 3, 2026-11-14)

`supabase/web3_02_grupos_escritura.sql`, aplicado el 14-nov (marcha atrás: `supabase/web3_02_rollback.sql`). Hook de token:
md5 `120f45468bc1db690a4c5655e7a7d48c` (el de web0_01) → `54a4444f713eea227049396021d27ebd`.

| Qué | Antes | Después |
|---|---|---|
| rol `yala_web` | — | sin login, miembro de `yala_mcp_reader` (hereda), `authenticator` puede entrar con él |
| `yala_mcp_access_token_hook` | web y conector → `yala_mcp_reader` | web → `yala_web`; conector → `yala_mcp_reader` |
| `web_add_group_expense(...)`, `web_add_group_settlement(...)` | — | `security definer`, EXECUTE solo `yala_web` (ver «Lote 3: escribir en Grupos») |
| `web_group_write_guard`, `web_group_active_member` | — | `security definer`, sin EXECUTE para nadie: las usan las dos de arriba |
| `create_group_invite` | EXECUTE `authenticated` | también `yala_web` |

Sonda tras aplicar: `yala_web` sin INSERT, UPDATE ni DELETE en ninguna tabla, sin EXECUTE en `apply_group_delta` ni en
las demás RPC de Grupos; `yala_mcp_reader` igual que antes. Con un token real de la web, PostgREST da 42501 a insertar,
cambiar y borrar en tablas y a `apply_group_delta` (`test/e2e/web.e2e.test.ts`).

**Producción: aplicado el 2026-11-16** (ver «Producción», abajo).

## Supabase staging (cambios del lote 3, 2026-11-14)

`supabase/web3_01_grupos_lectura.sql`, aplicado el 14-nov (marcha atrás: `supabase/web3_01_rollback.sql`):

| Qué | Antes | Después |
|---|---|---|
| `yala_is_web_reader()` | — | `security definer`, sin parámetros: ¿el token es del cliente OAuth de la web? (claim o sesión) |
| `split_groups`, `group_members`, `split_expenses`, `split_shares`, `split_settlements` | sin acceso para `yala_mcp_reader` | SELECT + política `web_reader_select` (cliente de la web y miembro o escritor del grupo) |
| `groups_pull_rows_*` (5), `is_group_member`, `is_group_writer`, `yala_try_decrypt` | EXECUTE solo `authenticated` | también `yala_mcp_reader` |

Sonda tras aplicar: `yala_mcp_reader` sigue sin EXECUTE en `apply_group_delta`, `create_group`, `join_group`,
`groups_forget_user` ni `record_groups_consent`, y sin INSERT ni UPDATE en ninguna tabla de Grupos.

**Producción: aplicado el 2026-11-16** (ver «Producción», abajo).

## Supabase staging (cambios del lote 1, 2026-11-14)

`supabase/web1_01_bandeja_y_sesiones.sql`, aplicado el 14-nov (marcha atrás: `supabase/web1_01_rollback.sql`):

| Qué | Antes | Después |
|---|---|---|
| `inbox_drafts` para `yala_mcp_reader` | sin acceso | SELECT con política de filas propias (como sus otras 9 tablas) |
| `yala_web_close_session(uuid)` | — | `security definer`; solo sesiones del cliente web y de `auth.uid()`; EXECUTE para `authenticated` y `yala_mcp_reader` |
| Barrido diario | — | `yala_web_sweep_sessions()` + cron `yala-web-sweep-sessions` (04:27 UTC): sesiones web sin uso en 31 días o con más de 91 |

**Producción: aplicado el 2026-11-16** (ver «Producción», abajo).

## Supabase staging (cambios del lote 0, 2026-11-13)

| Qué | Antes | Después | Marcha atrás |
|---|---|---|---|
| Cliente OAuth «Yala web (staging)» | — | `03e0f13b-818f-4a93-8e69-701ea6343fda`, confidencial, vuelta `…/auth/supabase/callback`. Secreto en `~/Secrets/yala-web-staging/supabase-oauth-client.json` | borrarlo en *Authentication → OAuth Server* |
| Hook `yala_mcp_access_token_hook` | md5 `0a03fb943169e9fcee294fca49710398` (mcp0_03) | md5 `120f45468bc1db690a4c5655e7a7d48c` (`supabase/web0_01_hook_web_client.sql`) | `supabase/web0_01_rollback.sql` |
| `uri_allow_list` | `yaladev://auth-callback` | + `https://yala-web-staging.misty-surf-6866.workers.dev/auth/callback` | quitar la segunda entrada |
| Site URL | la del conector | **sin cambios** | — |

Comprobado después de aplicar: el login normal de la app sigue saliendo `authenticated` y sin `client_id`.

**Producción: aplicado el 2026-11-16** con sus propios valores (ver «Producción», abajo).

## Producción (16-nov-2026)

Jürgen la quiere arriba para probarla con su cuenta personal, **sin enlazarla desde la web pública**. Informe:
`docs/web-app/produccion/index.html`.

| Pieza | Estado |
|---|---|
| Supabase producción (`kefvaiymtgytemwbltlz`) | Aplicados el 16-nov, uno a uno: `mcp0_01`–`mcp0_03` (con el id del conector como uuid nulo: el conector **no** está en producción) y `web0_01`, `web1_01` (instala `pg_cron`), `web3_01`, `web3_02`. Hook tras cada paso: `920d79e0…` → `d9a58193…` → `7a703d85…`. Huella final `63aa288a…`, la misma del ensayo |
| Auth de producción | Servidor OAuth encendido sin registro abierto; cliente confidencial «Yala web» `79c7e38e-409e-470f-9151-81784a02760c` (secreto en `~/Secrets/yala-web-production/` de la Mini); hook de token encendido; Apple con `pe.yala.app.web` delante de los ids de la app y Google con el cliente web delante; `uri_allow_list` = `https://app.yala-app.pe/auth/callback`. Site URL sin cambios. Foto de la config de antes: `~/Secrets/yala-web-production/auth-config-antes-20261116.json` (Mini) |
| Worker `yala-web-production` | **Atiende** en `https://app.yala-app.pe` desde el 16-nov (versión `696f2e82…`), con dominio propio, certificado, KV `yala-web-production-sessions` y los dos secretos subidos. Sin enlace desde la web pública |
| Turnstile | Widget «Yala web (producción)» (Managed, sin pre-clearance), de Dan. Clave pública en `wrangler.toml`; la secreta en `~/Secrets/yala-web-production/` de la Mini y como secreto del Worker. El OAuth de wrangler de la cuenta de Yala no trae el permiso de Turnstile |
| Gateway de producción | Desplegado el 16-nov desde 2.3 (versión `5d52cb6a…`; la anterior, `307ce4f4…`, sirve para `wrangler rollback`) con `WEB_GROUPS_READER` y `WEB_GROUPS_WRITER` en `"on"`. Hasta ese día el código apagaba las dos entradas en producción aunque el interruptor estuviera encendido; Jürgen eligió quitar esa condición (opción A). El despliegue subió también el cupo de recibos de Grupos (decidido el 14-nov). Humo: `/config` 200, rutas sin token 401, y la app del iPhone 14 sincroniza Grupos |
| App del iPhone | La publicada no conoce la web: «Navegadores conectados», vincular por QR y recoger lo apuntado en la web existen solo en Yala Dev (`ConnectedBrowsersConfig.baseURL` es `nil` fuera de `DEV_BUILD`). Lo apuntado en la web llega hoy solo a quien tenga el correo del banco preparado |

**Cómo se probó antes de tocar nada** (`supabase/ciclo_staging.py`, en la Mini con el token de la Management API):

- modo normal, sobre staging: las cuatro marchas atrás y los cuatro SQL, y la huella vuelve a la de partida. El 16-nov
  cazó que `web3_02_rollback.sql` dejaba atrás `web_member_ref` (la añadió el arreglo de Grupos del 15-nov): arreglado;
- `--produccion-simulada`: staging sin conector + la cadena generada para producción, sus marchas atrás y otra vez;
- `--ensayo-produccion` (16-nov): la cadena entera **dentro de producción**, aplicar → atrás → reaplicar → atrás, en una
  transacción que el RAISE final deshace. Valida contra la base real (sin `pg_cron`, sin conector). La huella de partida
  y la de la cadena coincidieron con la simulación.

**El login de la app tras encender el hook:** llamado directo con las 21 sesiones de la app que había (todas salen
intactas; la web sale `yala_web`; un cliente ajeno, 403), y un login real con una cuenta desechable (enlace de admin →
`/verify` → renovación): `role = authenticated` y sin `client_id`, como antes. La cuenta se borró al acabar.

**La prueba de punta a punta (16-nov, Safari del iPhone 14, cuenta de prueba test@yala-app.pe):** Turnstile pasa
solo; «Continuar con Google» entra y el Panel enseña el mismo saldo que la app (Efectivo −12,50 S/ y el mismo registro);
«Apuntar» deja el borrador en la cola de producción (`mail_drafts`, `source = web`, 3,50 «Prueba web produccion»);
Grupos se lee igual que en la app; «Salir de Yala web» cierra. «Continuar con Apple» (Face ID de Jürgen) entra en la
misma cuenta, que tiene las identidades de Apple y de Google, con el mismo saldo y el borrador en la Bandeja.

**Para que la app publicada recoja lo apuntado en la web** falta lo de la 2.3 del iPhone: `ConnectedBrowsersConfig.baseURL`
con `https://app.yala-app.pe` fuera de `DEV_BUILD` (hoy `nil`), que es lo que hace que la app pida `GET /mail/drafts`
también con sesiones web. Hasta entonces, el borrador espera en la cola (caduca como los del correo) y solo lo recoge
una app con el correo del banco preparado.

**Marcha atrás**, por orden: apagar el hook en Auth (un cambio de config, efecto inmediato); `web3_02_rollback` →
`web3_01_rollback` → `web1_01_rollback` → `web0_01_rollback` → `mcp0_03_rollback` → `mcp0_02_rollback` →
`mcp0_01_rollback` generados con los mismos ids; y la config de Auth de la foto. Copia física diaria de Supabase.

## Pendiente

- **Turnstile real.** Staging usa las claves de prueba de Cloudflare (siempre pasan). Producción necesita su widget
  (hostname `app.yala-app.pe`), que se crea en el panel de Cloudflare: `config.ts` rechaza las de prueba en producción.
- **Origen «Yala web» en la Bandeja del iPhone.** Hoy entra como «Automatización» con la evidencia «Yala web»: un origen
  propio pide un caso nuevo en `DraftSourceType`.
- **Cerrar sesión en el iPhone** no cierra las sesiones web (borrar la cuenta sí).
- **Producción**: ver la sección de arriba.

## Metas y categorías como en la app (YAL-871)

- **Metas.** La fecha va de hoy en adelante; lo exige el Worker (`escrituraPlanificacion.ts`), salvo la que la meta ya tenía. «Te faltan S/ X al
  mes» sale de `faltaAlMes` (`Metas.tsx`), con el mismo cálculo que el detalle; lo apartado en otra moneda se convierte con `en_usd` de
  `/api/metas/disponible`. Sin cuentas propias, `/api/metas` trae `sin_cuentas` y el vacío pide crear una.
- **Íconos.** `GRUPOS_DE_ICONOS` (`simbolos.ts`) es la lista de `IconColorPickerSheet.swift`; si la app suma uno, la prueba lo dice. «cart.fill» y
  «cart» son el mismo dibujo en Lucide: en el selector, el primero va relleno.
- **El orden de las etiquetas** (`tagsSortOrderNames`, nombres separados por «|»): lo sincroniza la app desde esta versión y la web lo cambia por
  `web9_25`. **Sin ella aplicada** se lee igual y al cambiarlo contesta `escritura_apagada`.
