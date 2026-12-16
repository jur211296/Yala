---
name: reference-abrir-la-vista-grande-de-un-aviso-en-simulador
description: Cómo abrir de verdad la vista ampliada de una notificación en el simulador (permiso, simctl push, pulsación larga con axe) y qué engaña
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Abrir la vista grande de un aviso"
---

- **Permiso:** con `-uitest` la app no lo pide al entrar en Notificaciones; sí al encender un resumen («Resumen del día»).
  Los interruptores y el «Permitir» del sistema van con `axe touch --down --up --delay 0.1`; `axe tap` no los mueve.
- **Aviso:** `simctl push <udid> com.jurgenschmidt.yala.dev x.apns` con `category` y el `userInfo` en la raíz del JSON.
- **Abrirla:** a los 2 s, `axe touch -x 200 -y 100 --down --up --delay 1.5`. Si la extensión se cae, deja un `.ips` en
  `~/Library/Logs/DiagnosticReports`: míralo antes de formar hipótesis.
- **Iterar:** compilar solo el scheme de la extensión y copiar su `.appex` dentro de una copia del `.app` tarda segundos.
- **Engaña:** el simulador asoma el teclado al abrir el aviso y cambia el alto disponible. No sé si pasa en un iPhone.

**Why:** XCUITest no toca avisos, y la vitrina dentro de la app salía verde con la extensión rota (YAL-465).
**How to apply:** en todo cambio a una extensión de avisos, una apertura real antes de cerrar.
