Yala
# Rediseño de la web de Yala con preview para comentarios
---
toca: Web/src, Web/public, Web/astro.config.mjs, Web/tailwind.config.mjs, Web/package.json, Web/package-lock.json, Web/REDISENO-WEB-2.0.md, docs/web-renovacion-2026-12, tickets/backlog/2026-12-04-web-rediseno-preview.md
modelo: fable
fable_aprobado_por: Jürgen, chat con Frank (4-dic-2026, t2231u): «Lanza sesión fable high en la Max»
fable_motivo: Es la primera versión del rediseño completo de la web (13 secciones, video, idiomas y tutoriales) y el objetivo central es un diseño original sin look de IA; Opus en high no basta para sostener juntas la dirección de diseño, la maquetación y la producción de video.
esfuerzo: high
cierre: cierras-tu
card: tablero-redisenar-la-web-de-yala-con-tus-eleccio-ir3c
pruebas-ui: no
---

## Contexto
El 4-dic una sesión (Fable, Max) propuso la renovación de yala-app.pe por secciones. Material en `origin/2.3.1`, carpeta `docs/web-renovacion-2026-12/`: `README.md`, `index.html`, capturas de hoy, maquetas PNG y el texto de cada alternativa en `fuente/contenido_a.py` y `fuente/contenido_b.py`. La página con las propuestas es https://claude.ai/artifact/Pvow3QERtqhX4W27JqSCiV. Esa sesión propuso y no construyó nada: `Web/` sigue igual.

Jürgen ya eligió (t2231u y t2232u). Ahora **se construye**: un rediseño completo de la web como preview navegable desde el celular, y esta sesión **se queda abierta** para recibir sus comentarios e iterar. Esta sesión NO cierra sola, no usa /cerrar-total y no mergea: la cierra Jürgen cuando él lo diga.

La web pública es **yala-app.pe**: proyecto Astro de `Web/` (Tailwind, i18n con 11 idiomas: es, en, de, fr, it, pt, pt-PT, nl, pl, ja, zh-Hans). Producción sigue la rama `1.0` (Vercel). La app (`Yala/`, `webapp/`) es otra cosa.

## Las elecciones de Jürgen, sección por sección
El número y la letra son los de la página de propuestas. Las alternativas están descritas en `fuente/contenido_a.py` (secciones 1 a 6) y `fuente/contenido_b.py` (7 a 13). Léelas antes de construir.

| # | Sección | Elige | Qué es | Nota de Jürgen |
|---|---|---|---|---|
| 1 | El hilo de la portada | **A** | Llega solo, comparte, entiende | Sin cambios a la elección. |
| 2 | Hero y primera pantalla | **A** | Se anota solo | Evalúa poner **videos al lado estilo tutorial** en vez de pantallazos. |
| 3 | Funciones | **C** | Un día con Yala | Está bien quitar lo de «entiende». El tablero de funciones en cards (A) le parece hecho por IA: **no lo construyas**; el recorrido «un día con Yala» va con diseño original. |
| 4 | Yala IA y Conecta tu IA | **A** | Dos puertas | |
| 5 | Compartido (hoy «Grupos») | **A** | Tres maneras de compartir | Le gusta también la B («Divide esta boleta»): **hazla rotativa** dentro de A si funciona y evalúa sumar video ahí. Justifica en el cierre si sí o no. |
| 6 | La Bandeja y el correo del banco | **A** | Todo llega a un solo lugar | |
| 7 | Precios | **A** | Las ocho puertas | Compartido entero gratis; sin promesas que la app no cumple. Sin cambios de precio ni de lo que incluye Pro. |
| 8 | Privacidad y confianza | **A** | Tú eliges dónde viven | Además entra aquí la **viñeta de privacidad bajo «Lo que NO hacemos»** (`privacyNotTitle` en `Web/src/i18n/translations.ts`): decide dónde va mejor, déjala en la propuesta y explica el porqué. Si no ubicas cuál viñeta es, la identificas con `git log` de esa clave y lo dices en tu primer mensaje. |
| 9 | Dudas y ayuda | **A** | Ayuda por temas (tras los arreglos de C) | Incluye el arreglo de la ayuda en tema claro. |
| 10 | Navegación y pie | **A** | Las palabras de la app | |
| 11 | Página de invitación | **A** | Qué te espera (con el QR de B) | Sin importes reales. |
| 12 | Páginas por función | **A** | Once páginas con imagen | Ver «Tutoriales» abajo. |
| 13 | Yala en el navegador y el cierre | **A** | Franja de Yala web y cierre firmado | Yala web llega con la 2.4: la franja no promete fecha. |

## Qué se pide
Orden de trabajo:

1. **Paso 0.** Confirma contra `origin/2.3.1` y `origin/2.4` qué hay hoy en `Web/` y que nadie más esté rehaciendo la web (tablero y PR recientes). Si hay un choque, para y dilo con `BLOQUEANTE:`. Lee los PR 1311 (Compartido) y 1315 si te sirven para el contenido. Lo justo, sin análisis de más.
2. **Dirección de diseño, antes de construir.** Jürgen pidió «lo menos IA posible»: diseños originales y rompedores, nada de cards genéricas, degradados morados, íconos en círculos, rejillas de tres columnas iguales ni textos de relleno. Revisa **todas** las referencias y skills que tenemos para esto (en `~/.claude/skills/`: `frontend-design`, `emil-design-eng`, `better-ui`, `better-layout`, `better-typography`, `better-accessibility`, `web-design-guidelines`, `app-designer-pro`, `ai-product-video`, `video-shotcraft`, `remotion-*`; y `docs/ux/`, `docs/disenos/`, `Web/REDISENO-WEB-2.0.md`, `Web/REVISION-WEB-UX-A11Y-2026-09-03.md`, `marketing/marca/` y `marketing/motion-piloto/` solo para leer). Busca además en X y en la web recomendaciones **nuevas y recientes** (últimos meses, diciembre 2026 incluido) sobre cómo evitar que un sitio parezca generado por IA, y aplica lo que valga. Deja una nota breve de dirección en `docs/web-renovacion-2026-12/direccion-de-diseno.md` con: qué referencias usaste, qué reglas anti-IA aplicas, qué decidiste no hacer y por qué.
3. **Construir el rediseño en `Web/`** con las elecciones de arriba. Elementos reales de la app siempre que se pueda: sus componentes visuales, tipografías, íconos, formas, textos y capturas o video de la app real. Paleta de colores de la app y accesibilidad (contraste AA, foco visible, objetivos táctiles, `prefers-reduced-motion`, textos alternativos, semántica y lectura con VoiceOver). Perfecto en celular primero: revisa a 360, 390 y 430 px de ancho y en escritorio.
4. **Imágenes y video con el tema y el idioma.** Si la web está en modo claro, las imágenes y videos se ven en modo claro; en oscuro, en oscuro; y cada idioma muestra su propia versión. Usa `<picture>` o `prefers-color-scheme` y también el selector de tema de la web (que puede diferir del sistema): el medio sigue al tema que la web muestra.
5. **Más video, rotativos y movimiento donde sumen**, no como adorno. Videos cortos, mudos, `playsinline`, con póster, carga diferida, peso cuidado (objetivo: menos de 1,5 MB por clip, formato webm y mp4) y sin autoplay fuera de pantalla. Los rotativos llevan pausa, teclado y no se mueven con `prefers-reduced-motion`. Presupuesto total de medios nuevos en el repo: unos 25 MB; si no cabe, dilo y propón dónde alojarlos, sin Git LFS.
6. **Idiomas: decide y justifica.** Jürgen no necesita todo en todos los idiomas. Evalúa dejar la web en **2 idiomas o en 6** (hoy son 11) con datos reales que encuentres en el repo y los docs (idiomas de la app, mercados de las ventas y de las descargas, costo de mantener video e imágenes por idioma y tema). Implementa en el preview la opción que recomiendas y deja el interruptor para pasar a la otra. Los idiomas que salen de la web redirigen al más cercano (no rompas URLs ya indexadas: `Web/public/_redirects`, `hreflang` y sitemap al día). No borres textos de traducción hasta que Jürgen confirme. La app sigue con sus 16 idiomas.
7. **Tutoriales: actualizar qué se muestra y por qué.** La app trae 12 guías con 38 clips (`Yala/Resources/tutorial-*.mp4`, solo para leer). Decide cuáles se muestran en la web, en qué orden, con qué explicación escrita y por qué, y deja ese criterio en `docs/web-renovacion-2026-12/tutoriales.md`. Los videos se **regraban con la app actual** (2.3.1) y el tema y los idiomas que quedan. Propón además **guías en video y PDF** para las funciones complejas: Apple Pay, correo del banco por reenvío, el anuncio dentro de la app y, si lo ves, la Bandeja, Conecta tu IA y dividir una boleta. Haz al menos dos guías completas de muestra (video y PDF, en `Web/public/guias/`) y lista las demás con su guion, tamaño y orden.
8. **Videos y capturas de la app real**, no maquetas: con el simulador de iOS en la Max o con el iPhone 14 por Device MCP. Se permite un **segundo simulador** (tope 2 en la Max); si el iPhone 14 está ocupado (candado de flota, ADR-132), sigue con simulador y no reintentes en bucle. Datos de ejemplo ficticios, sin cuentas ni correos reales de Jürgen. Para editar o componer video puedes usar Remotion y las skills de video; `marketing/remotion` se puede leer y correr, **sin modificarlo**: las composiciones nuevas viven dentro de `docs/web-renovacion-2026-12/video-fuente/`. Apaga y limpia los simuladores que levantes cuando termines cada tanda.
9. **Preview navegable.** Deja un preview web con una **URL que Jürgen abra desde el celular sin instalar nada**. Prefiere un deploy de preview de Vercel de la rama (nunca `--prod`, nunca el dominio yala-app.pe ni sus alias; revisa si el proyecto exige iniciar sesión y, si la protección bloquea el acceso, resuélvelo con un enlace compartible oficial de Vercel). Si no se puede, un túnel público estable al servidor de `Web/` (por ejemplo un Cloudflare Tunnel rápido) dejando la URL y cómo se reinicia. El preview lleva `noindex`. Verifica tú mismo la URL con el navegador a ancho de celular en claro y oscuro antes de entregarla.
10. **Primera entrega y espera.** Cuando el preview esté arriba, escribe un mensaje de entrega con: la URL, qué ves en cada sección (las 13), qué decidiste en idiomas y en tutoriales, qué no alcanzaste y qué quieres que Jürgen comente. Luego **espera sus comentarios en esta ventana** y itera sobre la misma rama y el mismo preview, sin cerrar. Cada tanda de cambios, un commit claro (sin firma de IA) y el preview al día.
11. **Artifact visual de Claude**, entregable final además del preview: lo decidido (sección por sección, con captura del preview), lo que se descartó y por qué, los idiomas, los tutoriales y guías, y lo pendiente de comentar. Enlázalo en la entrega y actualízalo después de cada tanda de comentarios. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
12. **Ticket con su card.** La card ya existe y va en el encargo (`card:` arriba). Crea `tickets/backlog/2026-12-04-web-rediseno-preview.md` al empezar. Si el índice de tickets (`docs/TICKETS.md`) ya se genera solo, no lo commitees a mano.

## Qué NO hay que tocar
- **No mergees a `1.0` ni a `2.3.1`, no despliegues a producción y no toques yala-app.pe ni sus alias.** La decisión de merge y de deploy es de Jürgen. No abras PR ni marques auto-merge hasta que él dé el visto bueno; si el preview exige un PR, que sea borrador y sin auto-merge.
- No cambies la política de privacidad ni los términos (`PrivacyPage`, `TermsPage`, `privacy.astro`, `terms.astro`) ni su contenido legal: si el rediseño los afecta, descríbelo como decisión pendiente. La viñeta de «Lo que NO hacemos» de la portada sí entra.
- No cambies precios ni lo que incluye Pro: si algo lo pide, es una pregunta para Jürgen.
- No toques `Yala/`, `YalaTests/`, `webapp/`, `gateway/`, `marketing/` ni `tickets/` fuera del ticket de arriba. No toques los `.ckdb` sin commitear de ~/Yala ni hagas checkout allí.
- Producción sigue en `1.0`: no empujes nada a esa rama. Tampoco a `2.3`.

## Cómo se sabe que esta bien
- Hay un preview con URL que abre en el celular, con las 13 secciones según las elecciones de la tabla y sin las cards de «tablero de funciones».
- Todo se ve bien a 360, 390 y 430 px y en escritorio, en claro y en oscuro, y los medios siguen al tema y al idioma. Contraste y foco revisados.
- Los idiomas están decididos y justificados, con redirecciones de los que salen.
- Los tutoriales tienen criterio escrito, clips regrabados con la app actual y al menos dos guías de muestra en video y PDF; el resto, con guion.
- El artifact visual está enlazado, y la sesión queda abierta esperando comentarios de Jürgen.
- Ninguna línea fuera de lo declarado en `toca:` cambió, y nada llegó a producción.

## Cómo trabajar (común)
- Sin firma de IA en commits ni PR. Español neutro latinoamericano en todo texto visible. Primera versión de textos nuevos en español; di qué implicaría llevarlos a los demás idiomas que se queden.
- Arranca sobre `origin/2.3.1`. Rama `encargo/<slug>` de esta sesión.
- Pipeline serial de Max: sin compilar con un simulador booteado; si compilas la app, un solo `xcodebuild -jobs 2`; mira la carga antes. Ninguna espera de más de 3 min sin escribir avance. Peso del repo: no commitees video fuente sin comprimir ni `node_modules`.
- Borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; nunca los de una sesión viva.
- Mientras esperas comentarios, no dejes simuladores booteados ni navegadores de más.

## Paso 0 — decisiones

> Resueltas sin nadie delante (sesión manual, Jürgen comenta después sobre el preview): las recomendaciones se
> dan por buenas y se discuten en la entrega. Hechos medidos el 4-dic: `Web/` es idéntica en `1.0`, `2.3.1` y
> `2.4`; nadie más rehace la web; el PR 1300 (legales) toca `Web/src/i18n/translations.ts`.

**D1 · ¿Dos idiomas o seis?** → Dos (español e inglés) en el preview, con interruptor a seis (`PUBLIC_WEB_LANGS`).
Por qué: cada medio se multiplica por idioma y por tema; con dos son 4 versiones por pieza y caben en 25 MB, con seis son 12. Jürgen ya dejó en español e inglés las páginas por función y la ficha. Alternativa descartada: seis con medios en inglés para cuatro de ellos, que incumple «cada idioma muestra su versión».

**D2 · ¿Dónde viven los textos nuevos?** → En `Web/src/content/` (archivos nuevos), completos en español e inglés. `translations.ts` no se edita ni se le borra nada.
Por qué: el PR 1300 lo está cambiando y el encargo pide no borrar traducciones. Alternativa descartada: claves nuevas en `translations.ts`, que choca al mergear.

**D3 · ¿A dónde redirigen los idiomas que salen?** → Portada y ayuda de todos van a inglés. El portugués iría a español, que es lo más cercano, pero `vercel.json` manda `/` a `/pt/` por idioma del navegador y `/pt/` → `/` haría un bucle (corregido al medirlo). Sus páginas legales se quedan en su idioma. Se declaran en `astro.config.mjs` y `public/_redirects`.
Por qué: `vercel.json` está fuera del `toca`. Alternativa descartada: borrar las páginas, que rompe URLs indexadas.

**D4 · ¿Cambia el tema por defecto?** → No: oscuro por defecto y claro si la persona lo elige. Los medios siguen la clase de tema de la web, no la del sistema.
Por qué: es una decisión previa del dueño y el encargo no la reabre.

**D5 · ¿Qué tipografías?** → Bricolage Grotesque 800 en titulares (ya es de la web y de la bienvenida de la app), la del sistema en el texto (SF en iPhone y Mac, como la app) y la redonda del sistema en importes. Sale Inter.
Por qué: Inter es el primer delator de sitio hecho con IA y no es de la app. Alternativa descartada: una serif de display, que es el nuevo molde.

**D6 · ¿Sigue la palabra rosa?** → Solo en «hiciste.» del hero y del cierre, con la barra sólida de la marca. Ninguna otra palabra de acento en la página.
Por qué: es la firma de la marca en redes; repetida sería el molde.

**D7 · ¿Cómo se ven las «tres maneras» de Compartido sin tres tarjetas?** → Un selector con un solo escenario; la boleta viva de la alternativa B es el escenario de «Una boleta». Avanza sola con botón de pausa, se detiene al tocar y no se mueve con reducción de movimiento.
Por qué: Jürgen pidió la boleta rotativa y rechazó las cards. Alternativa descartada: carrusel que desliza solo sin control.

**D8 · ¿Qué enseña el hero?** → Video real de la Bandeja al lado del titular y un selector de origen que cambia la fila de ejemplo.
Por qué: Jürgen pidió video estilo tutorial en vez de pantallazo.

**D9 · ¿Cómo se graba la app?** → Yala Dev de `2.3.1` en el simulador de la Max, lanzada con semillas `-uitest-*`, `-userTheme` y el idioma por argumento; se conduce desde fuera (axe) y se graba con `simctl`. No se toca `Yala/` ni `YalaUITests/`.
Por qué: el encargo prohíbe tocar la app. Alternativa descartada: un XCUITest nuevo, que cambiaría el proyecto.

**D10 · ¿Yala web se anuncia?** → La franja se ve en el preview rotulada «Próximamente», sin fecha y sin botón activo; «Entrar» no aparece en el menú. Un interruptor la oculta.
Por qué: Jürgen pidió no prometer fecha.

**D11 · ¿Dónde va «Lo que NO hacemos»?** → Dentro de Privacidad, debajo de los dos modos, con el texto de la sección 12 de la política.
Por qué: el bloque original dejó de pintarse el 4-sep y su tercera viñeta se borró el 12-oct por falsa; al lado de «tú eliges dónde viven» es donde se cree.

**D12 · ¿Se nombra la cuenta en la nube y Tu IA, pese a la regla de marca del 13-oct?** → Sí.
Por qué: las elecciones del 4-dic para las secciones 4 y 8 son posteriores y la 2.3 ya está publicada.

**D13 · ¿Qué guías completas de muestra?** → Las dos que se pueden grabar enteras en el simulador; se confirma al recorrer la app (candidatas: dividir una boleta y correo del banco por reenvío).
Por qué: Apple Pay pasa por la app Atajos, que el simulador no automatiza.

**D14 · ¿Cómo se entrega el preview?** → Deploy de preview de Vercel por CLI, nunca `--prod`, con `noindex`; si la protección lo bloquea, enlace compartible de Vercel; si no, túnel.

**D15 · ¿El QR de la invitación?** → Se dibuja en el servidor (la página de invitación ya es dinámica) con `qrcode-generator`, y solo se enseña en pantallas anchas.
Por qué: el enlace es distinto para cada persona; no se puede generar al compilar, y hacerlo en el servidor no añade JavaScript al cliente. Es la única dependencia nueva.
