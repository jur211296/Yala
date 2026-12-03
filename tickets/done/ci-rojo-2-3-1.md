---
id: ci-rojo-2-3-1
status: done
priority: high
area: "ci, qa"
created: 2026-12-02
updated: 2026-12-03
source: "card del tablero «CI de 2.3.1 en rojo: la tanda 2 de pruebas unitarias se corta por tiempo y el banco de interfaz de lo tocado llega a su tope»"
---

# CI de 2.3.1 en rojo: la tanda 2 «cortada por tiempo» y el banco de interfaz de lo tocado en su tope

## Lo medido

**La tanda 2 no se colgó ni fue lenta.** En el push del 2-dic a las 16:32 Lima (run 46975431507) el job
no tiene pasos y lleva la anotación de GitHub «The job was not acquired by Runner of type hosted even
after multiple attempts»: GitHub no le dio máquina y lo canceló a los 15 min. Del 19-nov al 2-dic, 11 jobs
`xcode-27` de 640 runs de QA murieron así, en el build y en las tres tandas, en PR y en pushes. Las tandas
están equilibradas: el paso pure-logic fue de 11 a 23,5 min en los cinco runs de 2.3.1, la tanda 2 nunca
fue la más pesada, y su tope es de 40. Los tres pushes siguientes a 2.3.1 salieron verdes. **No se
re-reparte ni se sube ningún tope.** Relanzar solo esos jobs va en un workflow nuevo, fuera del alcance:
card «CI: relanzar solo los jobs macOS que GitHub no llegó a asignar».

**El banco `interfaz-de-lo-tocado-test.sh` estaba al límite siempre**, no por un pico: 246 s en verde
y 301 s en los dos rojos, con tope de 300. El conjunto de pruebas no creció. Cada llamada real del
selector tardaba ~19-29 s en la Mac, y el 86 % era `tipos()`: limpiaba los comentarios de cada fichero
de la app dos veces con un bucle carácter a carácter en Python (~11 s) y buscaba los usos con una
alternancia de miles de nombres de tipo (~16 s).

## Lo hecho

- `sin_comentarios` pasa a una sola expresión regular con el mismo comportamiento. Comparada con la
  versión vieja en 203 759 entradas (200 000 aleatorias con `"`, `\`, `/`, `*` y saltos; casos límite;
  todos los `.swift` del repo): cero diferencias.
- `tipos()` limpia cada fichero una vez y cruza sus palabras con los tipos declarados, en vez de la
  alternancia. Con la semilla de hash fija, la salida (texto, JSON y avisos) es idéntica a la vieja en 7
  merges reales × 2 techos.
- Banco: un caso nuevo fija la limpieza de comentarios con una tabla de casos límite (mata dos mutantes),
  y cada llamada real lleva un techo de 60 s que nombra la regresión antes de que el CI corte sin decir
  por qué. El banco pasa de 41 s a 6 s en la Mac.
- `qa.yml`: nota en el job `unit` sobre cómo reconocer un job no adquirido, para no confundirlo con un tope.

## Fuera

- El selector no era determinista ya antes: card «El selector de interfaz de lo tocado elige clases
  distintas en cada corrida sobre el mismo diff».
- La UI sale «skipped» en todo push a propósito (solo nocturna o dispatch); 2.3.1 y 2.4 no tienen
  nocturna: card a nombre de Jürgen.
