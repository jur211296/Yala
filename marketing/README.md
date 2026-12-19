# marketing

Único árbol vivo de marketing de este repo. **Nada de lo que hay aquí se publica solo**: son
borradores, plantillas y herramientas. Publicar en App Store Connect o en redes es un paso a mano.

> **Si una publicación de Yala falla en alguna red, se reintenta siempre, sin esperar la confirmación de
> Jürgen** (decisión de Jürgen, 15-nov-2026). Después del reintento se comprueba en el perfil que salió una sola vez.

> **Todo vídeo, reel, carrusel y estática de Yala sigue el estilo de Kesef** (Gon, @gonahmias; decisión de Jürgen,
> 7-dic-2026): abre con un dolor concreto y el logo va después; textos en pantalla de 2 o 3 palabras con la palabra
> clave en el color de marca; la tarjeta del gasto sale del teléfono para mostrar el resultado; una función por bloque
> (título + línea de apoyo); cierre con un resumen en chips y la placa de marca con CTA. Siempre modo oscuro y lenguaje
> simple. En piezas fijas se aplica lo mismo en versión quieta. Manda sobre [`marca/`](marca/) en la estructura; los
> colores siguen siendo los de Yala. Las plantillas viven en la biblioteca de la Max
> (`~/Claude/marketing/biblioteca/_fuente/semana8/`).

> **Desde la semana 10, cada pieza de redes abre con una frase simple y natural de beneficio** (decisión de Jürgen,
> 18-dic-2026): «Se registra solo», «Tu IA para tus finanzas», «Te ayuda con todo». No se enfoca cada post en una sola
> funcionalidad ni se abre con el nombre de una función: las funciones y las pantallas reales van adentro. Afina el
> «dolor primero» del estilo Kesef: la apertura puede ser el beneficio dicho en simple. Plantillas de esa tanda:
> `~/Claude/marketing/biblioteca/_fuente/semana10/`.

> **Páginas de producto personalizadas del App Store (Voz, Grupos, Yala IA): en pausa hasta que la 2.4 esté más
> avanzada** (decisión de Jürgen, 15-dic-2026), para no rehacerlas. Al retomarlas: revisar los tres textos, cambiar
> «Grupos» por «Compartido» y pedir el sí de Jürgen antes de enviarlas a revisión.

## Por dónde empezar

| Quiero… | Ve a |
|---|---|
| Saber cómo se ve una pieza de Yala (colores, titular, pill, logo) | [`marca/`](marca/) |
| Saber qué trae 2.1 y cómo enseñarlo en un vídeo | [`funcionalidades/`](funcionalidades/) |
| Copiar un texto listo (posts, hilo, ficha de la tienda) | [`copys/`](copys/) |
| Preparar la ficha 2.1 (capturas, encabezado, ícono) | [`assets/checklist-2.1.md`](assets/checklist-2.1.md) |
| Planificar la semana en IG y X | [`calendario/`](calendario/) |
| Hacer un post, una portada de reel o un carrusel sin Figma | [`plantillas/`](plantillas/) |

## Carpetas

### Contenido

- [`marca/`](marca/): el sistema visual. Paleta navy, brillos rosa/azul/teal, titular blanco con
  una palabra subrayada, pill tag y logo, con los hex medidos. El tono y las palabras no se repiten
  aquí: viven en [`docs/planning/BRAND-VOICE.md`](../docs/planning/BRAND-VOICE.md).
- [`funcionalidades/`](funcionalidades/): una ficha por función de 2.1, con qué gana el usuario, el
  guion de la demo, dónde se graba y su evidencia en el código.
- [`copys/`](copys/): textos de 2.1 corregidos con el criterio de copy de 2.1.
  - [`changelog-2.1.md`](copys/changelog-2.1.md): post y hilo de X, y las Novedades.
  - [`app-store-2.1.md`](copys/app-store-2.1.md): Novedades, texto promocional, subtítulo, keywords y la descripción que hay que cambiar.
- [`assets/`](assets/): [`checklist-2.1.md`](assets/checklist-2.1.md). Specs de Apple 2025-2026 y qué
  hace falta para enviar la ficha 2.1.
- [`calendario/`](calendario/):
  - [`plantilla-semanal.md`](calendario/plantilla-semanal.md): IG + X, con su checklist de copy.
  - [`x-presencia-minima.md`](calendario/x-presencia-minima.md): handle y tono de la cuenta de X.
- [`plantillas/`](plantillas/): HTML a tamaño real. Post 1080×1350, portada de reel 1080×1920 y carrusel. Se exportan con Chrome headless.

### Herramientas (sin cambios)

- `App Store/`: metadata actual, PNGs de iPhone y de iPad en ES y EN, y scripts en uso.
- `screenshots-appstore/`: el generador de capturas y el post diario automático.
- `remotion/`: **estudio de demos en vídeo**. Footage real del iPhone y motion al estilo de Apple,
  renderizado por código. Piezas 9:16 y 16:9 del pack 2.1. Empieza por
  [`remotion/docs/OPERACION.md`](remotion/docs/OPERACION.md).

- `motion-piloto/`: **piloto de Claude Motion** (4-nov-2026). Tres piezas, el veredicto y cuándo usarlo
  en lugar de los reels de HyperFrames. Empieza por [`motion-piloto/README.md`](motion-piloto/README.md).

Las tres son hermanas y ninguna sustituye a otra: el generador saca **capturas** para la ficha,
Remotion saca **vídeo** para redes y las plantillas sacan **imágenes** para redes.

`Web/` sigue en la raíz del repo, porque es un sitio independiente.

## Criterio de copy de 2.1 (vale para todo lo de aquí)

- «Más de 50 divisas», sin cifra exacta.
- Grupos vive en la nube de Yala, **nunca** en iCloud.
- Exportar es gratis en todos los períodos, en CSV y en Excel.
- Ni la cuenta en la nube (Modo Nube) ni el conector de Claude salen en nada público.
- Nunca «no almacenamos nada en servidores».

Viene de la política 2.1 (PR #469).

## Decisiones de Jürgen del 1 al 3 de diciembre de 2026

1. **Las cuatro dudas del barrido de idiomas 2.3 no se le piden a Frank** (1-dic): los términos de uso en portugués más
   cortos, el nombre del asistente (Yala AI, KI o IA), los avisos viejos en pt-PT y la portada y el soporte de Portugal.
   No bloquean la 2.3; se sigue con el build definitivo y su OK final.
2. **Privacidad de la ficha de Yala** (1-dic): se publica la categoría «Correos o mensajes de texto» (vinculada a la
   persona, solo para la funcionalidad de la app, sin rastreo). «Datos de fallos» y «Rendimiento» quedan publicadas tal
   como están (no vinculadas, solo funcionalidad). Lo carga Dan; es la etiqueta pública, no un envío a revisión.
3. **Lo que no bloquea la ficha de la 2.3 pasa a la 2.4** (2-dic), por ejemplo completar las localizaciones que faltan de
   las suscripciones de Yala Pro.
4. **Vídeo de X «Deja Splitwise, usa Yala»** (3-dic): no se muestra la importación de archivos de Splitwise o Tricount,
   porque puede fallar. El camino que se enseña es crear el grupo con el mismo nombre y anotar los saldos iniciales.
   Todo lo de grupos se presenta como gratis y en esa pieza no se nombra Yala Pro. El vídeo vive en la biblioteca de la
   Max (`~/Claude/marketing/biblioteca/reels/splitwise-a-yala/`).

## Decisiones de publicación de Jürgen (2026-11-09)

1. **Los posts de X de Yala van siempre en español.** No hay excepción en inglés ni calendario EN para X: las piezas
   nuevas se producen solo en español neutro latinoamericano. Las versiones EN que ya existen no se borran.
2. **La semana del 9 al 15 de noviembre se publica pieza por pieza, a mano**, sin reactivar ninguna rutina de
   publicación. Vale para esa semana; volver a automatizar es otra decisión, y la toma Jürgen.

## Decisiones de esta reorganización (2026-10-13)

1. **No se movió nada de lo que ya funcionaba.** `App Store/`, `screenshots-appstore/` y `remotion/`
   siguen en su sitio, porque sus scripts dependen de esas rutas (`asc-extra-locales-2.0.py`, el
   generador, el post diario y su `launchd`).
2. **`x-presencia-minima.md` pasó a `calendario/`** con `git mv`. Ningún script lo citaba; solo lo
   citaban los borradores de `~/Claude/lola-borradores/`, que están fuera del repo.
3. **La marca sale del código y no del feed.** Los posts de @yala_app.pe no se pudieron abrir sin
   sesión. Los valores se tomaron del render del post diario, que es lo que genera esos posts, y
   de la web. Falta confirmarlos contra el feed.
4. **En redes manda la paleta del post diario**, no la de la web, que es más saturada. Las dos
   están en `marca/`.
5. **El logo y el ícono no se copian**: `marca/` enlaza a los ficheros de origen, para que no haya
   dos versiones.
6. **Los copys de 2.1 se corrigieron con el criterio de arriba.** Cada fichero termina con su tabla de
   correcciones. Lo principal: entra la exportación gratis, y Grupos ya no está «bloqueado» por la
   política, sino a la espera de su despliegue en Vercel.
7. **Hay una ficha nueva, `09-exportar-gratis`**: la exportación gratis la trae el PR #469 y el
   borrador del 12-oct no la tenía.
8. **El ritmo del calendario (IG 3 posts y 2 reels, X uno al día) es un punto de partida**, no una
   decisión. Se ajusta con las métricas.
