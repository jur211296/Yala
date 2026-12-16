---
id: 2026-12-15-barrido-qa-2-4-build-3-hallazgos
status: backlog
priority: low
area: qa
created: 2026-12-15
updated: 2026-12-15
card: YAL-467
source: Barrido QA de 2.4 antes de la build 3 (card YAL-467). Informe en docs/qa/barrido-2-4-build-3/informe.md
---

# Hallazgos del barrido de 2.4 antes de la build 3

Cinco hallazgos. Ninguno frena la subida. Cuatro van arreglados en el PR del barrido; queda abierto el H1.

## H1 · La mascota se llama «Yala IA» donde la app dice «Yala AI» o «Yala KI» — baja, no frena, abierto

- Card: [YAL-470](https://linear.app/yala-pe/issue/YAL-470/la-mascota-se-llama-yala-ia-en-ingles-aleman-y-japones-y-la-app-dice).
- Qué pasa: la bienvenida, las cabeceras de los tutoriales y la marca «Prepared by Yala IA» usan «Yala IA» en los 16
  idiomas. El resto de la app dice «Yala AI» en inglés, japonés, neerlandés y polaco, y «Yala KI» en alemán.
- Es a propósito: `MascotaTests` y `MascotaBienvenidaTests` fijan que el nombre no se traduce. Cambiarlo es una decisión
  de Jürgen.
- De paso: `mascotabienvenida.paso.inicio` dice «abrir a Yala» en pt, pt-BR y pt-PT, y casi toda la app dice «o Yala».
- Desde: nuevo, posterior a la build 2 (#1487 y #1491).

## H2 · En el iPhone SE, la mascota recortaba el título de la presentación de Grupos — baja, no frena, arreglado

- Qué pasaba: «Comparte gasto…» con texto XXL en español, y en alemán y portugués también con el texto de fábrica. Con la
  mascota apagada no pasaba.
- Desde: nuevo, posterior a la build 2 (#1489).
- Arreglo: Yala IA sale solo si todo cabe (`ViewThatFits`), que es la regla ya decidida de la mascota. Prueba:
  `PresentacionGruposCabeUITests`.
- Resto conocido: en alemán con texto XXL el título se corta igual sin la mascota. Ya pasaba antes.

## H3 · Con texto XXL en el iPhone SE, un aviso perdía el dato — baja, no frena, arreglado

- Qué pasaba: «PRUEBA-Netflix · S/ 44.90 venció…», sin decir cuándo, en «Por vencer» y en el chip «Avisos».
- Desde: nuevo, posterior a la build 2 (#1476).
- Arreglo: el diseño a todo el ancho que ya existía para texto de accesibilidad entra desde XXL.

## H4 · Tras vaciar los datos, Importar ofrecía deshacer registros que ya no estaban — baja, no frena, arreglado

- Qué pasaba: «Tu última importación: 3 registros. Puedes deshacerla durante 24 horas» después de vaciar, de eliminar la
  cuenta o de cerrar sesión. El registro guarda importes, fechas y categorías de quien estaba antes.
- Desde: viene de antes. `ImportUndoService` ya está así en la 2.3.1 publicada.
- Arreglo: los borrados se llevan ese registro. Prueba: `ImportUndoTrasVaciarTests`.

## H5 · El check obligatorio `gateway` estaba en rojo y ningún PR podía entrar en 2.4 — alta de proceso, no es la app, arreglado

- Qué pasaba: `gateway/test/connector.dedup.test.ts` usa una fecha fija del 15-nov y la cola caduca a los 30 días, así
  que cae desde el 15-dic. El servidor no cambió.
- Arreglo: el mismo de #1498 (reloj fijo en esa prueba), autorizado por Frank para no esperar a ese PR. Los PR abiertos
  con ese rojo necesitan un rebase sobre 2.4 cuando esto entre; volver a lanzar el CI no recoge la base nueva.
