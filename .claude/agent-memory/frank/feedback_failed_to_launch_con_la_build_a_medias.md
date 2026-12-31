---
name: failed-to-launch-con-la-build-a-medias
description: «Failed to launch … No such process» en todos los simuladores = la build seguía escribiendo el .app; mira el exit de SU log antes de culpar al simulador
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "«Failed to launch» con la build a medias"
---

«Simulator device failed to launch com.jurgenschmidt.yala.dev» con `Launchd job spawn failed` (código 163) en un
simulador recién creado y después también en el 17 Pro no era el simulador: la `build-for-testing` seguía corriendo y el
`.app` estaba sin firmar (`codesign -v`: «code object is not signed at all»). El «exit 0» que leí era de OTRA tarea en
segundo plano (el banco de widgets) volcada en el mismo comando.

**Why:** costó un borrado del SE, un reinicio y casi lo descarto para medir en el 17 Pro (29-nov-2026, pulido 2.3).

**How to apply:** antes de correr pruebas, espera el `^exit` y el `TEST BUILD SUCCEEDED` del log de ESA build, uno por
comando; si una app no lanza en ningún simulador, `codesign -v` al `.app` primero. Relacionado: [[gate-en-serie-tambien-contra-ti]].

**La variante que no falla (31-dic-2026, YAL-890):** una build que pasa de 10 min se va sola al segundo plano y el comando
siguiente arranca igual. Las 427 suites salieron en verde con el binario ANTERIOR, porque la build aún no había escrito el
nuevo. Un verde también se comprueba: la hora del `TEST BUILD SUCCEEDED` va antes que la de la prueba.
