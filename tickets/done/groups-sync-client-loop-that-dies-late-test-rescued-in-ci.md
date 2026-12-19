---
id: groups-sync-client-loop-that-dies-late-test-rescued-in-ci
status: done
priority: medium
area: "pruebas, CI, Grupos"
created: 2026-12-03
updated: 2026-12-18
source: "lote L06 de 2.3.1 (cuarentena de pruebas inestables), encargo 2026-12-03-ci-cuarentena-y-medicion-8-dic"
---

# `loopThatDiesLate_doesNotStealTheNewLoopsHandle()` falla en el CI y pasa al repetirla

**Dueño:** Frank. **Por qué importa:** la cuarentena pasa a «bloquear» el 8-dic. Este caso de `GroupsSyncClientTests` está en
la lista desde el 2026-12-03 (`qa/cuarentena.json`), solo el caso: la suite tiene 112. **Vence el
2026-12-17**: para entonces, arreglado (y fuera de la lista) o borrado con su porqué.

**Lo medido:** la medición del 1-dic (`docs/verificacion/medicion-2026-12-01/`) contó 3 rescates de la
suite (23, 27 y 30-nov). Las anotaciones del 27-nov al 3-dic nombran este caso en los dos de esa ventana.
Ninguno quedó rojo tras repetirlo.

**Inferido, sin medir:** la prueba mata el loop viejo y arranca uno nuevo desde dentro de la primera
llamada HTTP del stub, y después espera a que el viejo muera. Comprueba que el handle publicado es el del
nuevo y que su sueño largo (`installCuttableNap`, índice 2) se corta desde fuera. Si el loop nuevo no ha
llegado a su segundo sueño cuando `stopLoop()` lo cancela, `nap.cancelled` no sale `[true]`. Sería una
carrera de la prueba, no del cliente; hay que confirmarlo con el mensaje del rojo (`gh run view <run> --log`
del job de la tanda) antes de tocar nada.

**Hecha cuando:** se sabe qué expectativa cae, el caso espera a la condición que necesita, una semana de
CI sin rescatarlo y sale de `qa/cuarentena.json`.

## Arreglado en PR #1365 (2026-12-07)

**El rojo, leído en el CI:** en los tres jobs cae la línea 2060, `nap.cancelled == [true]` con `nap.cancelled → [false]`.
Es la carrera inferida, con dos matices. El sueño largo duraba **400 ms**: en un runner cargado vencía solo, antes de
que la prueba parara el loop, y acababa sin cancelación (`[false]`). Y no era siempre «el segundo»: qué loop llega antes
a dormir depende de la carga. Es una carrera de la prueba, no del cliente.

**El arreglo:** el loop nuevo tiene su propio sueño cortable (el primero que llega sin cancelar dura 30 s hasta que lo
cortan), y la prueba espera a que esté dormido (`nap.sleeping`, tope de 30 s) antes de pararlo.

**Cifras en la Mini** (`Yala Dev`, iPhone 17 Pro con iOS 27.2, 10 iteraciones seguidas por caso, `yes` en todos los núcleos):
antes del arreglo, 10/10 con carga ~21 y 10/10 con carga ~44; después, 10/10 con carga ~71. **La Mini no reproduce el
rojo del CI**, así que la prueba que discrimina es el mutante, no la cuenta.

**Mutante:** con 600 ms de espera tras la muerte del viejo (lo que hace un runner lento), la prueba vieja cae 2 de 2 con
el mismo mensaje del CI (`nap.cancelled → [false]`); la nueva pasa 2 de 2.

**Sigue en `qa/cuarentena.json`**: sale tras una semana de CI sin rescate, en un PR propio.

## Cerrado el 2026-12-18: sale de la cuarentena

**Lo medido:** del 8 al 19-dic, 521 corridas de `qa.yml` y 289 con pruebas unitarias, desde el día siguiente al arreglo:
**cero rescates y cero rojos** del caso. En la Max, ×3 repeticiones en verde. Sale de `qa/cuarentena.json` sin tocar la
prueba (card YAL-343; lote `tickets/done/2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial.md`).
