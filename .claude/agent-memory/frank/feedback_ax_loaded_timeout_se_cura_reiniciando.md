---
name: ax-loaded-timeout-se-cura-reiniciando
description: «Timed out waiting for AX loaded notification» con 0 casos, o 60 s por paso con «App animations complete notification not received»: reiniciar el iPhone 17 Pro; repetir sin reiniciar no sirve
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "AX loaded timeout: reinicia el 17 Pro"
---

Volvió a pasar el 2026-11-07 (3 de 3 tras apagar y encender para editar un plist); la misma cura funcionó a la primera.

Si el runner de XCUITest muere con «The test runner failed to initialize for UI testing (Timed out waiting for AX
loaded notification)», la corrida no ejecutó nada: es entorno, no test. Repetirla tal cual volvió a fallar igual (2 de
2, 2026-11-06). Lo que la curó: `simctl shutdown` + `boot` del iPhone 17 Pro, y un caso suelto de calentamiento antes del
subconjunto del gate (verde a la primera).

**Why:** salió tras tener dos simuladores arrancados (el SE de una reproducción y el 17 Pro) con el disco a 13 GB; el
centinela decía «estuviste solo», así que no era una colisión.

**How to apply:** al ver ese mensaje, no relances el gate: apaga cualquier simulador extra, reinicia el 17 Pro, corre un
caso suelto y luego el subconjunto. Si creas un simulador para reproducir (el SE), apágalo y bórralo en cuanto acabes,
antes del gate. Relacionado: [[el-carril-espera-a-cola-a]].

**Variante del 2026-11-24 (Mini, simulador recién arrancado con `simctl boot`):** la corrida SÍ ejecuta, pero cada
paso espera 60 s con «App animations complete notification not received, will attempt to continue». Dos casos de una
hoja tardaron 1.007 s y 700 s y se comieron el presupuesto de 30 min de interfaz de un encargo nocturno. `shutdown` +
`boot` y los mismos casos bajaron a 40-55 s. ⇒ si el primer caso pasa de ~3 min, cuenta esa línea en el log
(`grep -c "animations complete notification not received"`) y reinicia antes de seguir: no esperes a que acabe.

**2026-12-15 (Max):** capturar en el SE mientras el 17 Pro corre XCUITest trae los 60 s por paso otra vez (5 pasos, 10
min perdidos). En la primera tanda no pasó, así que parece gratis y no lo es: con una corrida de interfaz viva, un solo
simulador encendido.

**2026-12-31 (Mini, YAL-908):** reiniciar no siempre basta. En «Dividir una boleta», tres de cuatro corridas cayeron en los
60 s por gesto tras escribir nombres, dos de ellas en el mismo caso y recién reiniciado el simulador. Al segundo cuelgue del
mismo caso, corta y dilo como inestable: seguir cuesta el tope de 30 min.
