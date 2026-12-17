---
name: congelar-la-app-para-reproducir-el-ci-lento
description: Un fallo que solo sale en el runner lento del CI se reproduce en la Max congelando la app a ratos (SIGSTOP 0,25 s / SIGCONT 0,05 s) mientras axe teclea; saturar la CPU con `yes` no basta
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: Congelar la app para reproducir el CI lento
---

El monto en CHF que perdía teclas caía en 4 de 7 corridas del CI y nunca en la Max: 0 de 44 tandas, también con 26-30
`yes` saturando la CPU. Con `kill -STOP`/`-CONT` al proceso de la app (el PID lo da `simctl launch`) salió 5 de 6 a
ritmo de dedo (medido el 2026-12-15, card YAL-483).

**Cómo:** `axe key-sequence --delay 0.15` para teclear, un bucle de STOP/CONT en paralelo y `axe describe-ui` para leer
el campo. Guiones en `~/Claude/entregas/Yala--lote-l26-pruebas-ui-estables/medir-monto/` (Max). Después, `simctl erase`:
teclear con axe deja el simulador en modo teclado físico.

**Cuándo:** antes de llamar «inestable» a una prueba que solo falla en el CI. Si con la app congelada falla igual, es un
fallo de la app que una persona ve cuando Yala se traba.

Y antes de creer una tasa de fallo del CI, mira en qué paso cae: `PanelHealthCompactUITests` es la prueba con la que
`qa.yml` calienta el simulador en cada tanda, y sus 16 rojos de siete corridas eran de ese calentamiento.

**Lo que no funcionó (Mini, 16-dic, YAL-517 parte 1):** tras varias tandas de STOP/CONT, la entrada del simulador muere:
`axe tap` responde «completed» pero ni el foco ni las teclas llegan, y el árbol de accesibilidad queda viejo; el hilo
principal de la app está en reposo (`sample`), así que no es la app. `simctl shutdown`/`boot` lo devolvió dos veces y una
no (en el formulario de cuenta); tras `simctl erase` + reinstalar, la Bandeja y la calculadora midieron bien (la cuenta
no se volvió a probar). Presupuesta un reinicio cada 2-3 pantallas medidas, y
verifica el foco tecleando ⌫ y un dígito: un «1» solo no entra en un campo con dos decimales.
