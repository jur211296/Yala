---
id: 2026-12-08-apple-pay-en-pausa-el-aviso-dice-por-revisar
status: done
priority: medium
area: settings
created: 2026-12-08
updated: 2026-12-14
card: YAL-56
source: Integraciones 2.4, parte 1 (limitación conocida que Jürgen pidió anotar con ticket y card, 8-dic)
---
# Apple Pay en pausa: el iPhone sigue avisando «Pago de S/ … por revisar»

**Qué pasa.** Desde Integraciones › Apple Pay la persona puede pausar Apple Pay. La pausa vive en el App Group y la lee
`ApplePayPendingStore.append`: con la pausa puesta, el pago no se encola y no llega a la Bandeja. Pero la acción de
Atajos (`Yala/App/Intents/QuickExpenseIntent.swift`) manda igual su notificación local «Pago de S/ 25,90 en Tambo por
revisar · Tócalo para aprobarlo», porque no mira la pausa: esa acción quedó fuera del `toca:` de la parte 1.

**Qué ve la persona.** Pausa Apple Pay, paga, y el iPhone le dice que el pago está por revisar. Al abrir la Bandeja no
hay nada.

**Arreglo propuesto (pequeño).** En `QuickExpenseIntent.perform()`, usar el `Bool` que ya devuelve
`ApplePayPendingStore.append`: si no encoló, no mandar la notificación (o mandar una que diga «Apple Pay está en pausa
en Yala»; decisión de producto). Prueba unitaria sobre el cableado y device-QA en el iPhone 14 con una automatización
real de Cartera.

**Por qué no se hizo en la parte 1.** El encargo no incluía la acción de Atajos en su `toca:`.

## Cierre (2026-12-14, lote «Retoques de la Bandeja», card YAL-434)

Con Apple Pay en pausa la acción de Atajos ya no manda nada: ni «por revisar», ni la tarjeta, ni el registro en el
gateway. Se eligió el silencio y no un aviso «Apple Pay está en pausa»: la persona pausó a propósito y un aviso por
cada pago repetiría lo que ya sabe (y pedía texto nuevo en 16 idiomas). Si el pago no se encola sin pausa (sin App
Group, no se pudo guardar), sale el aviso de error del atajo: antes también decía «por revisar».

`ApplePayQueuedNoticeLogic` en `QuickExpenseIntent.swift`. Prueba:
`YalaTests/BandejaRetoques1412/ApplePayPausaSinAvisoTests` (lógica, almacén con pausa real y orden del cableado;
mutante verificado). Falta la prueba con una automatización real de Cartera en el iPhone 14: guion en
`tickets/done/2026-12-14-bandeja-retoques.md`.
