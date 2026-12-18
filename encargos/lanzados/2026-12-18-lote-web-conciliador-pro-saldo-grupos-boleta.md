Yala
# Yala web: conciliador con 1 gratis al mes y Pro después, saldo inicial al crear cuenta y aviso si falla un gasto de grupo cerrado
---
toca: webapp/src/worker/conciliador.ts, webapp/src/client/app/Conciliador.tsx, webapp/src/client/i18n/areas/conciliador.ts, webapp/src/worker/lecturas/plan.ts, webapp/test/paridad/conciliador.test.ts, webapp/src/worker/escrituraCatalogos.ts, webapp/src/client/app/Cuentas.tsx, webapp/src/client/i18n/areas/cuentas.ts, webapp/supabase/web8_01_saldo_inicial_cuenta.sql, webapp/supabase/web8_01_rollback.sql, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/test/lote-web-conciliador-cuentas-grupos/, tickets/done/2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta.md
cierre: cierra-sola
esfuerzo: high
card: YAL-602
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 08:55 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Lote de hallazgos de la web de la noche del 17 al 18-dic, autorizado por Jürgen el 18-dic en el chat de Frank (decisión t2469u, recibo `01MA4NSR3YXKJAH76WPP83WEPR`). La regla del conciliador la decidió Jürgen el 18-dic (decisión t2470u, recibo `01MA4NSR5VNRG4MSGX3AMF7F01`): «Sobre el conciliador, uno gratis al mes. Lo demas pro.»

Cards en Linear (ciérralas con el mismo PR):
- **YAL-602** (Media, v2.4): Yala web — conciliador de PDF con 1 conciliación gratis al mes y Pro desde la segunda. https://linear.app/yala-pe/issue/YAL-602
- **YAL-596** (Media, v2.4): Yala web — poner el saldo inicial al crear una cuenta. https://linear.app/yala-pe/issue/YAL-596
- **YAL-564** (Media, v2.4): Yala web — si cierras un gasto o un pago mientras se envía y falla, nadie te avisa. https://linear.app/yala-pe/issue/YAL-564


## Qué se pide

### 1. Conciliador web: 1 gratis al mes, después Pro (YAL-602)
- Hoy el conciliador de PDF de la web (`webapp/src/worker/conciliador.ts`, `webapp/src/client/app/Conciliador.tsx`) no tiene límite ni candado.
- Quien no es Pro puede hacer **1 conciliación gratis por mes calendario** (en la zona horaria de la persona). Desde la segunda del mismo mes, la web muestra el candado de Yala Pro con la oferta, sin dejar conciliar. Quien es Pro concilia sin límite. El plan se lee como en Ajustes (`webapp/src/worker/lecturas/plan.ts`, `account_entitlements`).
- Cuenta como uso una conciliación que llega a comparar (no una subida que falla al leer). Decide el punto exacto y anótalo.
- El conteo vive en el servidor, no solo en la página. Sigue el patrón de `webapp/`; si hace falta una tabla o columna (Supabase o D1), deja la migración escrita con su rollback y la nota para Dan. No la apliques ni despliegues. Mientras la migración no esté aplicada, la web no debe romperse (si no puede contar, deja pasar como hoy y anótalo).
- Diseño del candado: usa Mobbin como referencia de candados o límites mensuales de funciones Pro en apps de finanzas, y respeta el estilo de la web de Yala.

### 2. Saldo inicial al crear una cuenta en la web (YAL-596)
- Hoy no se puede poner el saldo inicial al crear una cuenta desde la web: en la app es un registro de ajuste (`balance_adjustment_type = initial_balance`) y `web_personal_check_tx` de `web6_01` rechaza esa columna desde la web. La hoja de Nueva cuenta lo dice y manda al iPhone.
- Crea una función cerrada (por ejemplo `web_set_initial_balance`) o permite `initial_balance` con sus reglas, en la migración nueva `webapp/supabase/web8_01_saldo_inicial_cuenta.sql` con su rollback, siguiendo el patrón del alta de cuenta (`web7_05_onboarding_web.sql`, que ya crea el registro `initial_balance`).
- Agrega el campo de saldo inicial en la hoja de Nueva cuenta (`Cuentas.tsx`) y conecta la escritura (`escrituraCatalogos.ts`). Quita el texto que manda al iPhone.
- No modifiques `web6_01` ni `web7_05`. Nota para Dan para aplicar `web8_01`.

### 3. Aviso si falla un envío de grupo con la hoja cerrada (YAL-564)
- Al enviar un gasto o un pago de grupo, o un pago a una persona (`Grupos.tsx` ~L360 y ~L468, y hojas de `GrupoGestion.tsx`), se puede cerrar la hoja antes de que termine. Si el envío falla, el error se queda en la hoja cerrada y la persona cree que se guardó.
- Si el envío falla con la hoja cerrada, muestra un aviso visible (el aviso general de la web si existe) de que no se guardó, con opción de reintentar si encaja.
- Prueba que falle sin el arreglo.

## Qué NO hay que tocar
- La app iOS y el conciliador del iPhone.
- El motor de comparación del conciliador web.
- La compra de Pro (se hace en el iPhone).
- Migraciones ya aplicadas (`web6_01`, `web7_05`, etc.).
- Aplicar SQL o desplegar.

## Cómo se sabe que está bien
- Una cuenta gratis concilia una vez en el mes y la segunda vez ve el candado Pro; al mes siguiente vuelve a tener una gratis; una cuenta Pro concilia sin límite. Pruebas del conteo, del cambio de mes y del caso Pro.
- Crear una cuenta en la web con saldo inicial deja el registro `initial_balance` y el saldo correcto (prueba de la migración en local si hay base de prueba; si no, prueba de la escritura simulada).
- Un envío de grupo que falla con la hoja cerrada enseña un aviso.
- Pruebas nuevas de la web en `webapp/test/lote-web-conciliador-cuentas-grupos/`. `npm test` y `tsc` de webapp en verde.
- Capturas antes y después de los cambios visibles (candado Pro, saldo inicial, aviso), en claro y oscuro.

## Pruebas y dispositivos
- Es solo web: no compiles la app ni enciendas simuladores. Si igual hiciera falta, permiso para un segundo simulador (tope: 2 en la Max, 1 en la Mini) o el iPhone 14 de QA, con sus reglas (solo `Debug-Dev`, `test@yala-app.pe`, `PRUEBA-…` borrados, nada en Compartido ni grupos, nunca el iPhone 18 Pro Max personal).

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, un `Closes` por cada card del lote.
- Commits y PR sin firma de IA.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo. Si hace falta aplicar una migración o desplegar, deja la nota con los pasos para Dan.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero (API de pago, créditos, servicios con cobro) no se corre.
- Si algo de este encargo contradice una card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Si hay cambio visible, capturas antes y después en `capturas/`, listadas en el cierre.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (semi, lo menor y reversible): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · ¿Se parte el lote?** → No: un PR con las tres cards. Cada pieza es chica y Jürgen autorizó el lote junto. El `toca:` crece con ampliaciones puntuales (abajo), todas anotadas.

**D1 · ¿Dónde vive el conteo?** → En la D1 del gateway (binding `DRAFTS_DB`, la misma donde ya se lee el plan), tabla nueva `conciliador_web_uso` en `gateway/migrations/0011_conciliador_web_uso.sql` (fuera del toca). Por qué: el Worker escribe ahí sin pasar por RLS y junto al plan. Descartada: Supabase, que pediría otra función cerrada y otro permiso para algo que solo usa la web.

**D2 · ¿Qué es «una conciliación»?** → Cuenta principal + primer día del período. Volver a la misma (otro PDF, otro intento, reabrir la hoja) no gasta otra; otra cuenta u otro período del mismo mes piden Pro.

**D3 · ¿En qué punto cuenta?** → Cuando la página va a enseñar la comparación (`POST /api/conciliador/usar`, justo antes de pintar el resultado): un PDF que no se lee no cuenta. El servidor además frena `analizar` (si la gratis ya se gastó en otra, 403 `requiere_pro` sin datos) y `aplicar` (si no hay uso registrado lo registra; si es de otra, 403).

**D4 · ¿Qué mes?** → Mes calendario en la zona horaria de la persona (sus preferencias), como pide el encargo.

**D5 · Sin la tabla o con la D1 caída** → deja pasar como hoy y lo registra en el log. Así el Worker se puede desplegar antes que la migración.

**D6 · Diseño del candado** → Dentro de la hoja, en el lugar de la subida (patrón de Bonsai en Mobbin): título y ejemplo de la app (`conciliador.pro.*`), cuándo vuelve la gratis y que Pro se activa en el iPhone (la web no vende). Mientras queda la gratis, la hoja lo dice con la insignia «1 gratis este mes».

**D7 · Contradicción con la app** → La app regala UNA conciliación para siempre (`conciliador.giftUsed`); la web, una por mes. Gana el encargo (decisión de Jürgen del 18-dic); se anota en el cierre.

**D8 · Saldo inicial: ¿cómo se escribe?** → `web_set_initial_balance(p_account_id, p_tx_id, p_fields, p_row_hlc)` en `web8_01`, con las reglas del alta de `web7_05` (lista blanca de columnas, cuenta viva, propia, no archivada, no de sistema, misma divisa, monto ≠ 0) y una más: la cuenta no puede tener otro saldo inicial vivo. La web la llama justo después de crear la cuenta. Si falla, la cuenta queda creada y la hoja lo dice. Reintentar con el mismo id no duplica.

**D9 · Subcategoría del saldo** → La «Ajuste de saldo» sembrada, buscada por su nombre en cualquiera de los idiomas de la semilla; si no existe, sin categoría. La web no crea subcategorías aquí.

**D10 · Fecha y signo** → Día 1 del mes en curso a medianoche de tu zona (como el alta de la web). El monto va con el signo que escribe la persona, como en el alta.

**D11 · Aviso de grupos** → Un aviso general, visible en cualquier pantalla (pintado en `Shell.tsx`), que sale solo si el envío falla con la hoja ya cerrada; con «Reintentar» (reenvía lo mismo, con el mismo id: no duplica) y cerrar. Cubre todas las hojas que envían y se pueden cerrar: gasto, pago (grupo y persona), editar gasto, nuevo grupo, ajustes del grupo y dividir una boleta (de ahí el «boleta» del slug).

**D12 · Pruebas que fallan en la base** → Cuatro ficheros de `test/paridad` tienen la hora fija en 18-dic 15:00 UTC y `jose` comprueba la sesión con la hora real: desde las 16:00 UTC fallan 27 pruebas y tumbarían el CI de cualquier PR. Se arreglan aquí fijando `Date` en esas pruebas (fuera del toca).

Ampliaciones fuera del toca: `gateway/migrations/0011_conciliador_web_uso.sql`, `webapp/src/client/app/api.ts`, `webapp/src/client/app/CuentaDetalle.tsx` (la hoja de Nueva cuenta vive ahí), `webapp/src/worker/escrituraPersonal.ts` (lista cerrada de funciones), `webapp/src/worker/rutasEscritura.ts`, `webapp/src/client/app/Shell.tsx`, `webapp/src/client/app/Personas.tsx` si hace falta, `webapp/src/client/app/DividirBoleta.tsx`, `webapp/src/client/i18n/areas/grupos.ts`, CSS de las hojas, los 4 ficheros de prueba de D12 y `qa/coverage/` si lo pide el gate.
