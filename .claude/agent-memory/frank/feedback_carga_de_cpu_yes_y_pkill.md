---
name: carga-de-cpu-yes-y-pkill
description: Cargar la CPU con `yes` (hasta ×4 núcleos, load 71) no reprodujo ningún rojo «solo del CI»; lo que discrimina es un mutante de retraso. Y matar los `yes` con una variable de PIDs en zsh no mata nada
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "carga-de-cpu-yes-y-pkill"
---

Para simular el runner lento del CI cargué los 10 núcleos con `yes > /dev/null` y repetí el XCUITest del formulario a
medias: 0 rojos de 8 (2026-11-01). Y el `kill $PIDS` del final falló en silencio («illegal pid»): zsh no parte la
variable, así que los `yes` siguieron vivos hasta que lo vi en el `uptime`.

**Why:** dejar diez `yes` corriendo carga la Mini para todas las sesiones y para el gate siguiente.

**How to apply:** si vuelvo a cargar la CPU, limpio con `pkill -x yes` y lo compruebo con `pgrep -x yes`. Y no lo uso
como reproductor de rojos «solo del CI» de presentación: el que sí lo reprodujo fue una corrida normal justo después de
la suite unitaria. Ver [[project-5xj4-espera-la-nocturna-con-marcador]].

**Otra vez el 2026-12-07, con pruebas unitarias de carrera** (lote de pruebas inestables de 2.3.1): `yes` × núcleos × 4,
load 44–71, 10 iteraciones de las tres pruebas que el CI rescataba a diario: 10/10 antes del arreglo. Lo que sí sacó el
rojo exacto del CI (`nap.cancelled → [false]`) fue un **mutante de retraso**: 600 ms de `Task.sleep` en el punto donde
el runner lento se queda atrás, 2 de 2 en la prueba vieja y 0 de 2 en la nueva. Para una prueba que espera a reloj, el
mutante de retraso es el reproductor; la carga, no.

