---
id: 2026-12-06-bandeja-no-se-actualiza-desde-notificacion
status: done
priority: high
area: "inbox, bank-email, notifications"
created: 2026-12-06
updated: 2026-12-06
card: tablero-la-bandeja-no-muestra-el-movimiento-del-2j93
source: "Jürgen, 6-dic-2026 09:57 (Lima), con su cuenta real"
---

# La Bandeja no muestra el movimiento del banco al abrirla desde la notificación

> A veces recibo la notificación de un nuevo movimiento del banco, le hago clic rápido, me abre la Bandeja, pero no se
> actualiza sola: no aparece el movimiento. A veces tengo que cerrar la app por completo y volver a entrar, y ahí ya
> aparece.

## El camino, medido en el código (árbol de 2.3.1 del 6-dic)

1. El gateway lee el correo, deja el movimiento en la cola de la cuenta y **después** manda el push a **todos** los
   teléfonos de la cuenta (`gateway/src/mail/email.ts` → `notifyBankMailDraft`). El push lleva alerta,
   `content-available` y el id del borrador del servidor (`inbox/mail/<id>`).
2. Si iOS despierta la app, `YalaAppDelegate` trae la cola (`syncBankEmailFromPush`) y crea el borrador. Su identidad en
   la nube es el id del correo (`CorreoCompartido.identidad`), así que en los demás teléfonos llega con la misma.
3. El teléfono que llega primero confirma (`ack`) y el gateway lo borra de la cola. Los demás ya no lo encuentran en la
   cola: les llega por la sincronización de la nube, **cuando el primero lo sube**. Un teléfono despertado en segundo
   plano no corre su ciclo de la nube, así que puede quedárselo hasta que lo abran.
4. Al tocar la notificación: `NotificationService.routeTap` apunta la petición (`AvisoBancoApertura`) y abre la Bandeja.
   Al volver a primer plano, `handleBecameActive` pregunta UNA vez a la cola (`BankEmailDraftService.syncIfNeeded`), y
   esa pregunta **se descarta en silencio** si hay otra en curso (`inFlight`: la del push que acaba de despertar a la
   app) o si aún no hay sesión. Nadie vuelve a preguntar hasta la siguiente vuelta a primer plano.
5. La Bandeja abre el borrador solo si lo encuentra por el `Localizador`, que apunta lo creado **en este teléfono**:
   un borrador que bajó de la nube no lo abre nunca.

Por eso «a veces»: depende de qué teléfono gana la carrera, de si iOS despertó la app, y de si la pregunta del toque
chocó con la del push. Cerrar la app lo arregla porque el arranque en frío vuelve a preguntar y a bajar de la nube.
Inferido, no medido en el teléfono: no hay registro de cuál de las tres causas le tocó a Jürgen cada vez.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-06-bandeja-se-actualiza-desde-notificacion.md`) y en el cuerpo del PR.

## Hecho cuando

Al tocar la notificación con el borrador todavía sin llegar, la Bandeja dice que lo está buscando y lo abre en cuanto
llega, sin cerrar la app, en segundo plano y en arranque en frío. Tests de los dos casos.

## Resolución (2026-12-06)

- **Búsqueda tras el toque** (`BusquedaAvisoBanco`, en `Yala/App/Views/Inbox/BandejaDesdeNotificacion/`): al tocar el
  aviso, la app pregunta a la cola sin esperar al sondeo de 2 min y pide un ciclo de la nube, a los 0 · 1,5 · 3,5 · 6 · 10 ·
  15 · 22 · 30 s desde que está lista, hasta que el borrador aparece. En frío espera hasta 30 s a que el arranque monte el
  contexto. Los reintentos cubren la pregunta descartada por `inFlight`.
- **Se reconoce por su identidad** (`BorradorDeAvisoBanco`: `syncID` = id del correo, y si no, el localizador). La
  Bandeja abre por esa misma lectura, así que ahora abre también el borrador que creó otro teléfono de la cuenta.
- **«Buscando el movimiento del banco…»** en la Bandeja mientras dura: en lugar del vacío, o encima de los borradores.
- **El teléfono que trae el borrador desde el push lo sube a la nube** en sus segundos de segundo plano
  (`CloudSyncRuntime.cicloDesdeAviso`, sin reiniciar la cadencia ni cancelar el ciclo en vuelo; espera como mucho 6 s).
- Tests: `YalaTests/BandejaDesdeNotificacion/` (19: lógica, lectura del store con el caso «otro teléfono», búsqueda con
  motor falso en caliente y en frío, espera acotada y cableado) y `YalaUITests/BandejaDesdeNotificacion/` (frío y segundo
  plano, con el borrador llegando 4 s después por `-uitest-bank-mail-late`). Mutante: sin la búsqueda, el XCUITest en frío
  cae («la Bandeja no dijo que lo está buscando»).
- Capturas: `capturas/2026-12-06-bandeja-desde-notificacion/`.

### Sin medir en el teléfono

- Qué causa le tocó a Jürgen cada vez (otro teléfono, pregunta descartada o sesión sin listar en frío). El arreglo cubre las
  tres; el guion de QA está en el cuerpo del PR.
