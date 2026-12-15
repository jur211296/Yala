---
id: 2026-12-15-aviso-pago-automatico-vista-negra
status: done
priority: high
area: notifications
created: 2026-12-15
updated: 2026-12-15
card: YAL-465
source: Jürgen, captura desde TestFlight el 15-dic-2026 (https://linear.app/yala-pe/issue/YAL-465)
---
# El aviso del pago automático se abre como un recuadro negro vacío al mantenerlo presionado

Los botones salían bien; la vista grande (`YalaNotificacionAprobar`) no dibujaba nada.

## Causa

La extensión no enlazaba `UserNotificationsUI.framework`. De esa biblioteca solo se usa un protocolo, sin símbolos, así que
el enlazador la descartaba aunque el código la importe. Sin ella, iOS no encuentra la clase con la que abre la vista y
cierra la extensión antes de `viewDidLoad`.

Evidencia: reproducido en simulador (iPhone 17 Pro, iOS 27.2) con `simctl push` y pulsación larga; el informe del fallo
muere en `+[EXConcreteExtensionContextVendor _extensionContextClass]`, y `otool -L` no listaba la biblioteca. Con ella
enlazada, el mismo aviso enseña el pago y no hay fallo. No eran los datos, el App Group ni los colores.

## Qué se hizo

- La biblioteca se enlaza en el target. `NotificacionAprobarVistaTests` mira la extensión construida dentro de la app.
- Con la ficha ausente, rota o sin monto, la vista enseña el título y el texto del aviso (`Avisos24AprobarContenido`).
- iOS asoma el teclado un instante al abrir el aviso y dejaba el monto cortado arriba: al ocultarse, la vista se re-mide.
- Los tres botones no cambian.

Capturas: https://claude.ai/artifact/XwK5PSsZCMc5VxJ3iTT1oN

## Decidido sin consultar

- Ampliaciones del toca: `Yala.xcodeproj/project.pbxproj` (enlazar), `Avisos24Aprobar.swift` (lo que se enseña, para poder
  probarlo) y el archivo de cobertura del área.
- Corregir también el monto cortado por el teclado.

## Límites

- Sin probar en iPhone real: el 14 estaba en uso. Tampoco se sabe si ahí asoma el teclado.
- En el simulador, sin ficha, ese teclado se queda a la vista; con letra normal no tapa el texto ni los botones.
- Con la letra más grande la vista no cabe entera y iOS la abre por el final; se desliza hasta el monto.
