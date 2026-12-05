# Tutoriales y guías en la web: qué se muestra y por qué (4-dic-2026)

La app trae 12 guías en Ajustes, Tutoriales: 11 con video (38 clips, 7,1 MB) y la de Apple Pay, que va por pasos
con imagen. Esta nota decide cuáles llegan a la web, en qué orden, con qué texto, y qué guías nuevas hacen falta.

## El criterio

Una guía entra en la web si cumple al menos una de estas tres:

1. **Parte del trabajo pasa fuera de Yala.** El reenvío se configura en Gmail, el atajo en la app Atajos, el
   conector en Claude o ChatGPT. Ahí la persona está en otra pantalla, muchas veces en una computadora, y la guía
   de la app no la acompaña.
2. **Decide una descarga.** Quien duda quiere ver cuánto cuesta dejarlo andando antes de instalar.
3. **Se reenvía.** A alguien del grupo, a la pareja. Para eso sirve el PDF.

Lo que no cumple ninguna se queda **solo en la app**: son tareas que se hacen una vez, dentro de Yala, y la app ya
las enseña en su sitio.

## Las 12 guías de la app, una por una

| Guía de la app | Clips | ¿Va a la web? | Por qué |
|---|---|---|---|
| Apple Pay | pasos con imagen | **Sí, guía propia** | Se arma en Atajos, fuera de Yala, y es lo primero que promete la portada |
| La Bandeja: revisar y aprobar | 4 | **Sí, guía propia** | Es el centro de la app y decide la descarga |
| Crear un registro | 4 | **Sí, como clip** en «Un día con Yala» y en su página por función | Enseña que anotar son dos toques |
| Importar datos | 2 | **Sí, como clip** en su página por función | Responde «ya tengo mi historial en un Excel» |
| Crear presupuestos | 4 | **Sí, como captura** en «Un día con Yala» y en su página | Las alertas son parte de la promesa |
| Crear una cuenta | 3 | No | Se hace una vez, dentro de la app, con su asistente |
| Crear categorías | 4 | No | Personalización: solo importa ya dentro |
| Crear etiquetas | 2 | No | Igual |
| Pagos planificados | 5 | No | Igual; se cuenta en una línea en su página |
| Favoritos | 2 | No | Igual |
| Editar el Panel | 3 | No | Igual |
| Filtrar en el Panel | 5 | No | Igual |

Con esto la web no publica los 38 clips: usa **cinco clips cortos y una docena de capturas**, todos grabados de
nuevo con la app de hoy (2.3.1) y en las cuatro versiones (claro y oscuro, español e inglés). Los 38 de la app
existen en una sola versión, en español y con marco negro, y por eso no se reutilizan.

## Guías nuevas para las funciones complejas

Formato de cada guía: una página (`/guias/<guía>/`) con el **video de la app** al lado de los **pasos numerados**
(el texto no va dentro del video, para no rehacerlo por idioma) y un **PDF** de una o dos páginas con captura por
paso, para imprimir o reenviar. Orden: de lo que más promete la portada a lo que menos.

| # | Guía | Estado | Video | PDF | Por qué en ese lugar |
|---|---|---|---|---|---|
| 1 | Apple Pay: que el pago llegue solo | **Hecha** (video del 5-dic) | 47 s, 6 pasos, claro y oscuro (~1,1 MB) | 1 página | Lo primero que promete la portada; pasa por Atajos |
| 2 | Aviso del banco | **Hecha** (video del 5-dic) | 42 s, 6 pasos, claro y oscuro (~1 MB) | 1 página | Hermana de Apple Pay: la notificación de la app del banco |
| 3 | Correo del banco por reenvío | **Hecha** (video del 5-dic) | 36 s, 6 pasos, claro y oscuro (~0,8 MB) | 2 páginas, con 4 capturas | La mitad de los pasos pasa en Gmail, en una computadora |
| 4 | La Bandeja: revisar y guardar | **Hecha** (muestra) | 35 s, 5 pasos, claro y oscuro (~0,5 MB) | 2 páginas | Es el centro de la app y decide la descarga |
| 5 | Dividir una boleta | **Hecha** (muestra) | 45 s, 7 pasos, claro y oscuro (~0,7 MB) | 2 páginas | Se graba entera en la app y es lo que más se reenvía |
| 6 | Conecta tu IA | **Hecha** (video del 5-dic) | 45 s, 5 pasos, claro y oscuro (~0,8 MB) | 1 página | Pasa en Claude, ChatGPT o Grok |

**«Enséñame cómo» (comentario de Jürgen, 4-dic):** en la portada, cada camino de la Bandeja lleva un botón a su guía.
Por eso las seis tienen ya página y PDF, con los pasos tal como los escribe la propia app (`tutorials.applePay.*`,
`atajoParte2.bank.guide.*`, `conectaTuIA.*`, `correosGuia.*`). Captura y voz, que son Pro y no piden configuración,
llevan a su página por función.

Las seis están en `/guias/` y sus archivos en `Web/public/guias/`. Los videos se montan con
`video-fuente/guias/video.sh` a partir de un clip por paso, y los PDF con `video-fuente/guias/pdf.py`, que lee los
pasos de `Web/src/content/guides.ts`: la página y el PDF no pueden divergir. Lo único horneado en el video es una
pastilla «n/total» donde va la isla del iPhone; no tiene idioma.

**Por qué la segunda muestra es la Bandeja y no el correo del banco:** el reenvío se confirma en Gmail, fuera de la
app, y en el simulador no hay un buzón real que conteste. Se grabó lo que sí pasa dentro de Yala (Ajustes, tu
dirección y la guía de Gmail que trae la app) y con eso se hizo su PDF. El video completo se graba con un correo de
prueba en el iPhone 14.

**Sobre la número 5:** el encargo pide una guía de «el anuncio dentro de la app». Se interpretó como el **aviso
del banco** (la notificación de la app del banco, que un atajo lleva a la Bandeja), porque es la tercera función
de configuración de la misma familia que Apple Pay y el correo. Si era otra cosa, se cambia.

### Guiones de las que faltaban

Los cuatro videos se grabaron el 5-dic-2026 en el simulador con el esquema Yala en Debug (`captura/guia-apple-pay.sh`,
`guia-aviso.sh`, `guia-correo.sh`, `guia-conecta-tu-ia.sh`). Lo que pasa en Atajos, Gmail o Claude se enseña con la guía
que trae la propia app, no con la app de fuera: en el simulador no se puede comprobar que la automatización dispare.
Los guiones de abajo quedan como idea de una versión grabada en el iPhone.

**4 · Apple Pay con un atajo** (video ~40 s; PDF 2 páginas; español primero)
1. En Yala: Ajustes, Tutoriales, «Apple Pay». La app abre su guía.
2. En Atajos: pestaña Automatización, «Nueva automatización», «Wallet».
3. Elegir la tarjeta y «Ejecutar inmediatamente».
4. Añadir la acción de Yala que registra el pago.
5. Pagar con Apple Pay: el borrador aparece en la Bandeja.
- Nota de producción: los pasos 2 a 4 pasan en la app Atajos y el simulador no la automatiza. Se graba en el
  iPhone 14 de pruebas, con la tarjeta de prueba, o se arma con las cuatro imágenes que ya trae la guía de la app.

**5 · Aviso del banco con un atajo** (video ~40 s; PDF 2 páginas)
1. En Yala: Ajustes, «Avisos del banco», elegir el banco.
2. En Atajos: Automatización, «App», la app del banco, «Al recibir una notificación».
3. Añadir la acción de Yala «Registrar movimiento desde texto» con la variable Notificación.
4. Llega una notificación del banco: el borrador aparece en la Bandeja.
- Misma nota: se graba en el iPhone 14.

**3 · Correo del banco por reenvío, el video** (~50 s)
1. En Yala: Ajustes, «Correo del banco», «Copiar dirección».
2. En Safari: Gmail en versión de escritorio, Reenvío, «Agregar una dirección de reenvío», pegar.
3. De vuelta en Yala: aparece el código de Gmail; «Copiar código».
4. En Gmail: pegar el código y verificar; crear el filtro con el remitente del banco.
5. Llega un aviso: el borrador en la Bandeja.
- Se graba en el iPhone 14 con una cuenta de Gmail de prueba, sin correos reales.

**6 · Conecta tu IA** (video ~45 s; PDF 2 páginas)
1. En Yala: Ajustes, «Tu IA». Copiar la dirección del conector.
2. En Claude: Ajustes, Conectores, «Añadir conector personalizado», nombre «Yala», pegar la dirección.
3. Aceptar el permiso de Yala e iniciar sesión con Apple o Google.
4. Pedirle «apunta 25 de almuerzo».
5. En Yala: el borrador en la Bandeja, pestaña «De tu IA».
- Variantes para ChatGPT (pide plan de pago y modo desarrollador) y Grok, en el PDF.
- Los pasos 2 a 4 pasan en la app de otra empresa: se graban en pantalla de computadora, sin datos reales.

## Cómo se regraba

- **Clips y capturas de la web:** guiones en `docs/web-renovacion-2026-12/video-fuente/captura/`. Lanzan Yala Dev
  en el simulador con datos de ejemplo (`-uitest-seed …`), el tema por argumento (`-userTheme 1` claro, `2` oscuro)
  y el idioma por argumento, la conducen y la graban con `simctl`. No tocan el código de la app.
- **Los 38 clips de la app** se siguen regrabando con `qa/scripts/tutorial-videos/record.sh`; esa tubería no cambia.
- **Peso:** objetivo de menos de 450 KB por clip (450 px de ancho, MP4 y WebM) y de menos de 1,5 MB por video
  de guía.

## Qué implica llevar las guías a inglés

Regrabar cada video con la app en inglés (misma receta), rehacer las capturas del PDF y traducir los pasos de
`Web/src/content/guides.ts`. La página `/en/guides/` no existe todavía: en inglés el pie no enlaza a guías.
