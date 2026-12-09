Yala
# Republicar la guía de novedades de Yala con la 2.3.1 (la publicada sigue en la 2.3 build 16)
---
toca: docs/guias/novedades-2-3/
esfuerzo: medium
cierre: cierra-sola
card: tablero-republicar-la-guia-de-novedades-de-yala-eyxi
---

OK de Jürgen (6-dic 09:56 Lima), solo en la Max. Sesión chica.

El repo ya tiene la guía al día con la 2.3.1 (3) (`docs/guias/novedades-2-3/`, commit c44801bbe: `inventario.json`, `delta_2026_12_06_2_3_1_build3.json`, `plantilla.html`, `construir.py`). Lo que falta es republicar el artifact visual de Claude: el publicado todavía muestra la 2.3 (16). La build 1 y la 3 no lo hicieron porque las capturas viven en el bloque `<script id="data">` del artifact publicado (no están en el repo) y en la Mini no había Chrome con ventana. En la Max sí lo hay: lee el README de esa carpeta, extrae las imágenes por id a `capturas.json` (guárdalas en el repo para que no vuelva a pasar, si el tamaño es razonable; si no, anota dónde quedan), arma la guía con `construir.py` y republícala como artifact, en el mismo lugar que la anterior si se puede. Los ítems sin captura nueva quedan con texto. No hace falta compilar la app.

## Reglas de siempre
- Commits y PR sin firma de IA. No te saltes pasos ni inventes accesos: si falta algo así, `BLOQUEANTE:`.
- Al terminar: PR a `2.3.1` en auto-merge y cierra apenas el CI esté en marcha, sin esperar el verde.

## Cierre
Cierra sola con `/cerrar-total`. Incluye el link de la guía republicada, «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0

- **¿Dónde están las capturas?** En el bloque de datos del artifact de la 2.3 (16), que es público: se sacan con un
  Chrome sin cuenta, sin pedir acceso. Llegan 37, todas con su ítem en el inventario.
- **¿Se guardan en el repo?** Sí: 1,5 MB en un JSON es razonable y evita que vuelva a pasar.
- **¿Mismo lugar que la anterior?** Se intenta; si la cuenta no puede escribir en él (ya pasó con la build 13), URL
  nueva, pública, con las notas copiadas por id y la base declarada.
- **¿Gate?** El diff cae entero en `docs/` y `encargos/`: no hay nada que compilar.
