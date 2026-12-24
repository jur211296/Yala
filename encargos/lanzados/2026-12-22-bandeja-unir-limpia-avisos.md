Yala
# Bandeja: unir gastos limpia todas las tarjetas, avisos y servidor
---
card: YAL-716
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Views/Inbox/InboxView.swift, Yala/Services/DraftService.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift, Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift, Yala/Services/NotificationService.swift, YalaTests/BandejaUnirLimpiaAvisos/, tickets/done/bandeja-unir-limpia-avisos.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Si»).

## Contexto

Jürgen contó el 22-dic-2026: tras pagar con Apple Pay le salió la Live Activity de 80 soles del gasto y además el duplicado del correo. Entró a la app, en la Bandeja marcó «Es el mismo», los unió y luego aprobó, y solo se aprobó uno de los dos: quedó el aviso o la tarjeta del otro. La unión de la Bandeja tiene que ser definitiva y retirar todo lo que sobraba de ambos borradores.

Revisado en `origin/2.4` (22-dic-2026):

- **Unir:** `InboxView.joinSameExpense(_:)` (`Yala/App/Views/Inbox/InboxView.swift`) lee las claves de los dos borradores con `liveCardKeys(of:)`, une con `InboxArrivalJoin.joinPending` (`Yala/App/Services/InboxArrivalJoin.swift`, que borra el que llega y deja el registro en `holder.joinRecordRaw`) y llama `LiveActivities24CierreBandeja.cerrar(deBorradores: liveCardKeys, aprobado: false)`.
- **Cierre de tarjetas:** `LiveActivities24CierreBandeja` vive en `Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift`. Cierra las Live Activities de Apple Pay y del correo y cancela el respaldo, pero **solo avisa al servidor por el lado del correo** (`avisarTarjetaCorreo(.usada, ["draftId": id, …])`). No llama a `LiveActivities24ApplePay.avisarUsada(referencia:resultado:)` (`Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift`), que marca usada la fila de Apple Pay en `POST /mail/liveactivity/usada`. Así el servidor puede mandar después la notificación única del lado de Apple Pay.
- **Aprobar, descartar o borrar:** `DraftService` (`Yala/Services/DraftService.swift`) llama `clearNotices(ofDraftKeys:)` y `closeLiveCards(ofDraftKeys:)` con la clave del borrador principal (`ClaveBorrador.de(draft.createdAt)`), en `approveDraft`, `rejectDraft` y `deleteDraftPermanently` y equivalentes. **No incluye las claves de los borradores absorbidos**, que están en `InboxJoinRecord.members` (`Member.createdAt`, `Yala/App/Logic/InboxJoinRecord.swift`).
- **Notificaciones:** al unir, `joinSameExpense` no limpia de forma directa las notificaciones; la limpieza queda en el observador diferido `AvisosDeBandeja` (`ModelContext.didSave` con espera de 600 ms), que termina en `NotificationService.limpiarAvisos` (`removeDeliveredNotifications` / `removePendingNotificationRequests`).

## Qué se pide

1. **Al unir con «Es el mismo»:** además de cerrar las tarjetas y marcar usada la del correo, cancelar en el servidor el aviso del lado de Apple Pay de **ambos** borradores con `LiveActivities24ApplePay.avisarUsada(referencia:resultado:)` (o equivalente), pasando las referencias `applepay:` de los dos. El mejor punto es `LiveActivities24CierreBandeja.cerrar`, que ya conoce `tarjetas.applePay`, así aprobar, descartar y borrar también lo hacen.
2. **Al aprobar, descartar o borrar un borrador unido:** en `DraftService`, sumar a las claves del borrador las claves de los borradores absorbidos (`joinRecordRaw` → `InboxJoinRecord.read` → `members[].createdAt` → `ClaveBorrador.de`), para cerrar cualquier Live Activity pendiente, cancelar notificaciones locales y avisar al servidor por correo y por Apple Pay. Aplica a `approveDraft`, `approveDraftAsTransfer`, `rejectDraft`, `deleteDraftPermanently` y a los lotes (`bulkReject`, `bulkDelete`, aprobaciones en bloque).
3. **Limpieza explícita al unir:** al completar «Es el mismo», llamar directamente a la limpieza de notificaciones entregadas y pendientes de ambos borradores (`NotificationService.shared.limpiarAvisos(deBorradores:)`, que usa `removeDeliveredNotifications` y `removePendingNotificationRequests`), sin depender solo del observador diferido.
4. **Confirmar que la unión es definitiva:** pruebas unitarias nuevas en la subcarpeta propia `YalaTests/BandejaUnirLimpiaAvisos/` que verifiquen que al unir dos borradores y aprobar queda exactamente un gasto aprobado, cero borradores pendientes duplicados y las claves de ambos borradores (principal y absorbidos) se pasan al cierre de tarjetas, a la limpieza de notificaciones y al aviso al servidor por correo y Apple Pay, de modo que el servidor no vuelva a mandar la notificación única. Si hace falta, extrae la lista de claves a una función pura testeable.
5. **Validación en el iPhone de QA:** permiso explícito de hasta 2 simuladores en la Max, 1 en la Mini, o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Valida en el iPhone de QA si está conectado: Apple Pay + correo del mismo gasto, unir con «Es el mismo» y aprobar, comprobando que no queda ninguna Live Activity ni notificación sobrante. **Nunca** el iPhone personal de Jürgen ni datos reales. Si algo impide la prueba física, déjalo anotado con evidencia.
6. **Si tocas `gateway/`:** anota en el cierre que tras el merge se pasa automáticamente a Dan para desplegar. La sesión no despliega a producción.
7. Deja la nota del trabajo en `tickets/done/bandeja-unir-limpia-avisos.md`.

## Qué NO hay que tocar

- `gateway/`, salvo que sea imprescindible para que el servidor no vuelva a avisar; en ese caso, punto 6.
- La lógica de cruce de duplicados, «Son distintos» y «Separar».
- El diseño de la Bandeja y la unión con planificados o grupos.
- `Yala/Services/BankEmail/BankEmailClient.swift` (lo cambia YAL-714, en cola).
- Nada de datos reales de pagos ni de correos en pruebas.

## Cómo se sabe que está bien

Al unir dos borradores con «Es el mismo», desaparecen las Live Activities y las notificaciones de ambos, y el servidor queda avisado tanto por el lado del correo como por el de Apple Pay. Al aprobar, descartar o borrar el borrador unido queda un solo gasto (o ninguno), sin borradores pendientes duplicados ni avisos que vuelvan a salir después. Pruebas nuevas en verde, validación en el iPhone de QA o anotada con evidencia, y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Si un PR abierto toca los mismos archivos (hoy el PR #1658 toca `LiveActivities24Gestor.swift` en la parte de presupuesto), parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques. No esperes el CI ni el merge de ningún PR ajeno.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR. Lo descrito sigue vigente en
> `origin/2.4` al 22-dic, medido en el código.

**D1 · ¿Basta `ClaveBorrador.de(member.createdAt)`, como dice el encargo?** → No: se dan también las fechas vecinas (±4 valores de `Double`).
Por qué: el registro de unión guarda la fecha como milisegundos desde 1970 y ese viaje cambia los bits en la mitad de los casos
(medido: hasta 3 valores, y repetirlo no lo aumenta). Con la clave a secas, una de cada dos uniones seguiría dejando el aviso.
Alternativa descartada: guardar la clave exacta en el registro; no arregla lo ya unido y cambia un dato que viaja por la nube.

**D2 · ¿Dónde se suman los absorbidos?** → En `DraftService.draftKeys`, que usan aprobar, transferir, descartar, borrar, los lotes y «Es el mismo».
Por qué: una sola lista de claves; un camino nuevo la hereda.

**D3 · ¿Cuándo se avisa al servidor por Apple Pay?** → Con la regla que ya tiene el correo: tarjeta aún en la lista de iOS o borrador creado hace menos de 10 min.
Por qué: más viejo, el servidor ya mandó lo suyo; sin el tope, un lote de borradores viejos lanzaría llamadas inútiles.

**D4 · ¿Hace falta tocar `gateway/`?** → No. `POST /mail/liveactivity/usada` ya acepta el id del pago de Apple Pay y calla su notificación.

**D5 · ¿Los lotes limpian las notificaciones de los absorbidos?** → Sí, sin cambio: su limpieza retira todo aviso cuyo borrador ya no está pendiente, y el absorbido no lo está.

**D6 · ¿Y «Guardar» editado sin aprobar?** → Sin cambio. No está en el encargo, y los avisos del absorbido ya se retiraron al unir.
