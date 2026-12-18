Yala
# Grupos: invitar miembros por correo, con Yala mandando el correo desde el servidor (opción B)
---
toca: gateway/src/groups/invitarPorCorreo/, gateway/src/worker.ts, gateway/wrangler.toml, gateway/test/groups.invitarPorCorreo.test.ts, Yala/App/Views/Groups/GroupMembersView.swift, Yala/App/Views/Groups/InvitarPorCorreo/, Yala/App/Logic/InvitarPorCorreo/, Yala/Utils/L10n+GruposBuscarInvitar.swift, Yala/Resources/*.lproj/GruposBuscarInvitar.strings, YalaTests/GruposInvitarPorCorreo/, YalaUITests/GruposInvitarPorCorreo/, docs/propuestas/grupos-invitar-por-correo/, tickets/backlog/2026-12-17-grupos-invitar-por-correo.md, tickets/done/2026-12-17-grupos-invitar-por-correo.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-40
escrito: 2026-12-17
pruebas-ui: si
---

Escrito: 2026-12-17 11:05 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen decidió la opción B el 16-dic (decisión t2428u-invitar) y autorizó encolarlo el 17-dic hacia las 10:55 Lima, en el chat de Frank (decisión t2447u: «Si»). card YAL-40, https://linear.app/yala-pe/issue/YAL-40. Unas 2 h.

## Contexto
- Hoy, en Miembros del detalle del grupo (`Yala/App/Views/Groups/GroupMembersView.swift`), la tarjeta «Invita a alguien» acuña un enlace de invitación con token del servidor (`GroupInviteLinkMaker` / `Yala/App/Logic/GroupInviteLinkCreationLogic.swift`, RPC `create_group_invite` en `gateway/src/groups/rpc.ts`) y abre la hoja de compartir del sistema. Yala no manda correos de invitación.
- La propuesta con las tres opciones y la maqueta está en `docs/propuestas/grupos-invitar-por-correo/` (README.md y maqueta.html), del PR #1511 (mergeado el 17-dic). Léela primero: la opción B es la que hay que construir.
- La opción C (aviso dentro de Yala si el correo ya tiene cuenta) va en su propia card aparte y NO entra aquí.

## Qué se pide (opción B)
1. **App:** en Miembros, una entrada «Invitar por correo» que pide uno o varios correos (validación de formato y sin duplicados) y toca «Enviar». En la lista queda «Invitación enviada a a…@…» (correo enmascarado). Mismo estilo que el resto de Miembros; sigue la maqueta de la propuesta. Si el envío falla o se pasa del tope, aviso claro y amable. Sin red, el botón explica que hace falta conexión.
2. **Servidor (gateway):** una ruta nueva y autenticada igual que las otras rutas de grupos, que reciba el grupo y los correos, acuñe (o reuse) el enlace de invitación de siempre con la lógica existente y mande un correo de Yala con el nombre de quien invita, el nombre del grupo y el enlace. Código nuevo en `gateway/src/groups/invitarPorCorreo/`; en `gateway/src/worker.ts` solo el registro de la ruta.
   - Tope de unos 20 envíos al día por cuenta (reusa `gateway/src/ratelimit.ts` o `rate_limiter.ts`, lo que ya se use para topes por usuario). El envío 21 se rechaza con un código que la app traduce a un aviso claro.
   - Plantilla del correo (asunto y cuerpo, texto y HTML simple) en los 16 idiomas de la app, elegida por el idioma de quien invita.
   - La respuesta nunca revela si un correo ya tiene cuenta de Yala: misma respuesta para todos.
   - Envío de correo: hoy el gateway solo recibe correos (`gateway/src/mail/` es de entrada). Busca primero cómo sale la bienvenida de 2.3; si hay un mecanismo de salida, reúsalo. Si no hay ninguno, deja el envío detrás de una interfaz pequeña con un adaptador configurable por binding o variable de entorno y apagado por defecto (con un interruptor en `gateway/wrangler.toml`, solo para staging), sin crear cuentas, dominios ni secretos. Lo que haga falta para encenderlo (proveedor, remitente, binding o secreto, SPF/DKIM) queda escrito como nota para Dan.
3. **Textos** nuevos de la app en `GruposBuscarInvitar.strings` (16 idiomas), con su accesor en `Yala/Utils/L10n+GruposBuscarInvitar.swift`.
4. **Pruebas:** del gateway en `gateway/test/groups.invitarPorCorreo.test.ts` (tope 20/21, idioma de la plantilla, misma respuesta tenga o no cuenta, correo inválido, sin permiso en el grupo); de la app en `YalaTests/GruposInvitarPorCorreo/` (validación, enmascarado, aviso del tope) y una de interfaz en `YalaUITests/GruposInvitarPorCorreo/`.

## Qué NO hay que tocar
- La opción C, el flujo actual del enlace de invitación (solo reusarlo), el resto de Grupos y `gateway/src/mail/` (correo de entrada).
- Producción y despliegues: nada se despliega ni se aplica en producción, ni gateway, ni Supabase, ni web. Lo hace Dan después, con la nota del cierre. Ningún correo real a nadie: en pruebas, solo direcciones de prueba (`PRUEBA-…` o el dominio de staging) y con el envío simulado o en staging.
- Ningún servicio de correo con cobro: no crees cuentas ni actives planes. Si algo cuesta dinero, `BLOQUEANTE:` en «Necesita de ti».
- Datos reales de Jürgen: no se tocan. Grupos solo en staging, nunca en grupos reales. Nada en el esquema de iCloud de producción (solo Development; producción solo Dan con autorización). Nada de App Store Connect.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Cómo se sabe que está bien
- Con la cuenta de staging (Yala Dev, test@yala-app.pe), invitar por correo produce el correo (en staging o simulado) con el enlace que abre la invitación actual.
- El envío 21 del día se rechaza con un aviso claro en la app.
- Las pruebas nuevas cubren tope, idioma y que no se filtre si el correo tiene cuenta, y están en verde (gateway y app). La suite completa de la app, una sola vez antes del PR.
- Capturas antes y después de Miembros, en claro y oscuro.
- Nota para Dan en el cierre y en el cuerpo del PR: qué hay que configurar y desplegar para encenderlo.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador y no reintentes en bucle. Reglas del iPhone 14 (cuenta real de Jürgen con TestFlight):
  - Nunca instales un build Debug encima del Yala de TestFlight: solo Debug-Dev.
  - No toques datos reales ni modifiques los existentes. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar (la lista de lo creado y borrado va en el cierre).
  - Nada en Compartido ni en grupos. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
  - Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Las contraseñas y los códigos nunca van a un chat ni a un archivo.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de Miembros (claro y oscuro), el correo de invitación en dos o tres idiomas, el aviso del tope y la nota para Dan. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-17-grupos-invitar-por-correo.md` (card YAL-40). Al cerrar, pásalo a `tickets/done/2026-12-17-grupos-invitar-por-correo.md` con su nota: qué se hizo, capturas, nota para Dan y «Decidido sin consultar». Actualiza el README de la propuesta con lo construido.
- En el cuerpo del PR, `Part of YAL-40`.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Lo que pueda gastar dinero (API de pago, créditos de uso, servicios con cobro) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice la card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`qa/coverage/*.json`, `tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

## Paso 0

- Bienvenida de 2.3: no hay envío saliente en el gateway. Adaptador propio, apagado por defecto (`simulado` en staging).
- Las rutas se registran en `gateway/src/index.ts`, no en `worker.ts`. Ampliaciones: `index.ts`, `policy.ts`,
  `ratelimit.ts`, `errors.ts`, `env.ts`, `config.ts` y su prueba.
- El tope es todo o nada, con los que quedan en la respuesta. Se gasta al enviar.
- La app enseña la entrada solo si `/config` la anuncia; si no, nadie ve un botón que falla.
- Lo enviado se recuerda en el teléfono (7 días, por cuenta y grupo) y se borra al cambiar de persona.
- Ampliaciones en la app: `CloudRemoteConfig.swift`, `UITestHooks.swift`, `DataWipeService.swift`, las dos pruebas de
  cableado de App Attest y `.claude/rules/gateway-attest.md`.
