---
id: groups-sync-client-loop-that-dies-late-test-rescued-in-ci
status: backlog
priority: medium
area: "pruebas, CI, Grupos"
created: 2026-12-03
updated: 2026-12-03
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
