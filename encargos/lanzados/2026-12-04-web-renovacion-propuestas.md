Yala
# Renovar la web de Yala: propuestas por sección (añadir lo nuevo, quitar lo menos importante, enfocar lo más poderoso)
---
card: tablero-renovar-la-web-de-yala-propuestas-por-se-z5ne
toca: docs/web-renovacion-2026-12/, tickets/backlog/2026-12-04-web-renovacion-propuestas.md, tickets/done/2026-12-04-web-renovacion-propuestas.md, docs/TICKETS.md
modelo: fable
fable_aprobado_por: Jürgen, chat con Frank (4-dic-2026 08:49, hora de Lima): «Usa fable en la Max»
fable_motivo: Es la primera versión de un rediseño grande de toda la web (varias secciones, cada una con alternativas visuales); Opus en high no basta para sostener juntas la auditoría, las propuestas y las maquetas.
esfuerzo: high
cierre: cierra-sola
pruebas-ui: no
---

## Contexto
Jürgen pidió el 4-dic: «Encolemos una sesión para renovar la web: añadir lo nuevo, quitar lo menos importante y enfocarnos en lo más poderoso. Quiero más de una propuesta, diferentes secciones o partes de la web por separado.» Pidió Fable y la Max para esta sesión.

La web pública es **yala-app.pe**: el proyecto Astro de `Web/` (Tailwind, i18n con 11 idiomas: es, en, de, fr, it, pt, pt-PT, nl, pl, ja y zh-Hans). Producción sigue la rama `1.0` (Vercel; la mudanza a Cloudflare Workers está decidida para 2.4). Hoy `1.0` y `2.3.1` llevan lo mismo en `Web/`. La app (`webapp/`, «Yala web») es otra cosa y no entra aquí.

Lo que hay hoy en la portada (`Web/src/components/HomePage.astro`): hero con demo interactiva, y las secciones «anota», «entiende», «Yala IA» (Pro), «Grupos», «pricing» y «privacy», más FAQ, soporte, páginas por función (`Web/src/pages/funciones/`) y la página de invitación. La última renovación visual fue «liquid glass» de la 2.0 (`Web/REDISENO-WEB-2.0.md`).

Lo nuevo en la app que la web casi seguro no cuenta todavía (compruébalo contra el código y `docs/roadmap/`): 2.3 ya publicada y 2.3.1 y 2.4 en camino. Entre otras cosas:
- **Compartido**: una sola pestaña con Grupos y Personas, invitar a una persona sin crear grupo, dividir una boleta sin crear grupo, saldar por grupo o todo. Todo Compartido es gratis.
- **Correo del banco por reenvío**, avisos de Apple Pay y la **Bandeja** que une la misma compra venga de donde venga (Apple Pay, aviso, correo, web, IA), con emparejador y sugerencias.
- **Conecta tu IA** (conector MCP): la app lista y quita las IA conectadas.
- **Yala web** (ver el Panel y registrar desde el navegador; en camino).
- **Solo gastos**, Estadísticas honesta con pocos datos, importar y reimportar sin duplicar, «Comercios en común», Primeros pasos con el mes gratis de Pro, 38 tutoriales en vídeo, y los 16 idiomas de la app.

Pendiente ya conocido que esta renovación debe resolver o proponer: la web promete beneficios de Pro que la app no tiene (`pricingPro4` «Reportes avanzados», `pricingPro5` «Acceso adelantado», `pricingPro6` «soporte prioritario»). Ver `tickets/backlog/2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene.md`. Las puertas reales de Pro son ocho: voz, foto/PDF, Yala IA, resúmenes con IA, cuentas, presupuestos, temas Pro e iconos premium.

## Qué se pide
Esta sesión **propone, no implementa**. Termina con propuestas para que Jürgen elija sección por sección.

0. Paso 0: confirma contra `origin/2.3.1` y `origin/2.4` qué hay en `Web/` hoy y qué salió en la app desde la última vez que se tocó la portada. Revisa el tablero y los PR recientes por si ya hay una renovación de la web hecha o en curso (si la hay, para y dilo con `BLOQUEANTE:`). No hagas análisis de más: lo justo para que cada propuesta se apoye en algo real.
1. **Auditoría de la web actual** (breve): qué cuenta bien, qué sobra, qué falta, qué promete de más. Con capturas reales de hoy (escritorio y móvil, oscuro y claro) de cada sección, tomadas levantando `Web/` en local; sin tocar ni commitear nada de `Web/`.
2. **Propuestas por sección, cada una por separado y con 2 o más alternativas** (A, B y, si vale la pena, C): hero y primera pantalla; funciones (cuáles destacar, cuáles bajar); Yala IA y Conecta tu IA; Compartido (la sección hoy llamada Grupos); la Bandeja y el correo del banco; precios Gratis/Pro (las ocho puertas reales, sin promesas que la app no cumple; Compartido entero gratis); privacidad y confianza; FAQ y soporte; navegación y pie; la página de invitación; y las páginas por función si aplica. Si otra parte de la web merece su propia propuesta, agrégala.
3. Para cada sección: **qué añadir (lo nuevo), qué quitar (lo menos importante) y cómo enfocar lo más poderoso**, con el porqué en una frase y una recomendación tuya marcada.
4. **Maquetas visuales** de cada alternativa, en un artifact: para cada sección, «estado actual» (captura real) frente a cada propuesta (maqueta), una al lado de otra. Respeta la marca de Yala (revisa `Web/src/styles/global.css`, `docs/` de diseño y `marketing/marca/` solo para LEER) y el tema oscuro/claro. Los textos de las maquetas van en español neutro; di en cada propuesta qué implicaría llevarla a los 11 idiomas (no traduzcas en esta fase).
5. Un orden sugerido para implementar (qué primero, qué junto) y el tamaño aproximado de cada cambio, sin comprometer fechas.
6. Guarda el material en `docs/web-renovacion-2026-12/` (resumen corto en texto, capturas actuales y las maquetas en HTML/PNG) y súbelo en UN PR contra `2.3.1`, que solo toca `docs/`. Ticket con su card (todo ticket nuevo lleva card; la card ya existe y va en el encargo): créalo en `tickets/backlog/2026-12-04-web-renovacion-propuestas.md` al empezar y al cierre pásalo a `tickets/done/`.

## Qué NO hay que tocar
- **No despliegues a producción ni mergees a `1.0`.** La decisión de UI, producto y deploy es de Jürgen. Nada de `Web/` se modifica ni entra en ningún PR de esta sesión.
- No cambies la política de privacidad ni los términos (`PrivacyPage`, `TermsPage`, `privacy.astro`, `terms.astro`) ni su contenido legal: si una propuesta los afecta, descríbelo como decisión pendiente.
- No toques `marketing/` (es de otra lane: ficha de App Store, capturas y redes), `webapp/`, `gateway/` ni `Yala/` (la app).
- No hay cambios de precio ni de lo que incluye Pro: si una propuesta lo pide, queda como pregunta para Jürgen.
- Nada en `1.0` ni en `2.3`. No toques los `.ckdb` sin commitear de ~/Yala (si el trabajo choca con ellos: para y avisa con `BLOQUEANTE:`).

## Cómo se sabe que esta bien
Un artifact público con, por cada sección de la web, la captura de hoy y 2 o más propuestas lado a lado, con lo que se añade, lo que se quita, el enfoque y la recomendación; el PR de `docs/web-renovacion-2026-12/` entra en `2.3.1` con el CI en verde; y el cierre lista qué decide Jürgen, sección por sección. Ninguna línea de `Web/` cambió.

## Cómo trabajar (común)
- Sin firma de IA en commits ni PR. Español neutro latinoamericano en todo texto visible.
- Un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP quedan permitidos si hicieran falta para una captura de la app; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Arranca sobre `origin/2.3.1`. Un solo rebase antes del PR.
- Al cerrar deja la máquina limpia: apaga lo que levantaste (servidor local de la web, navegadores, simuladores), quita el worktree y las cachés si el PR ya entró.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), y el informe como Página (artifact visual), sin Markdown ni PDF como entregable.

## Paso 0 — decisiones

> Resueltas en autónomo (semi, sin nadie delante): las recomendaciones se dan por buenas. Se discuten en el PR.

Hechos cerrados antes de decidir (medidos el 4-dic sobre `origin/2.3.1`): `Web/` es idéntico en `1.0`, `2.3.1` y `2.4`;
no hay PR ni card de otra renovación de yala-app.pe (el PR legal abierto solo toca `Layout.astro` y lo legal); la última
vez que cambió el contenido de la portada fue el 4-sep (rediseño v3) y el 1-dic solo sumó idiomas.

**D1 · ¿Dónde se levanta la web para las capturas?** → En una copia de `Web/` dentro del scratchpad, con `astro dev`.
Por qué: `npm ci` y `.astro/` ensuciarían `Web/`, que no se toca. Alternativa descartada: capturar producción (no es la rama).

**D2 · ¿Qué forma tiene el entregable?** → Una página HTML generada (un `generar.py` con las piezas y el contenido), que
es a la vez el artifact y lo que entra en `docs/web-renovacion-2026-12/`. Por qué: una sola fuente para repo y artifact.
Alternativa descartada: el tipo «Design» de artifacts (lienzo): se lee mal desde el móvil y no deja HTML en el repo.

**D3 · ¿Cómo se comparan las alternativas?** → Por sección: captura real de hoy, lo que se añade, se quita y se enfoca,
y 2 o 3 maquetas vivas con los mismos datos de ejemplo, una al lado de otra en escritorio y apiladas en móvil.
Por qué: Jürgen decide desde el teléfono. Alternativa descartada: solo PNG (no cambian de tema ni de ancho).

**D4 · ¿Con qué se dibujan las pantallas de la app que la web no tiene en captura (Bandeja, Compartido, Tu IA)?** →
Con piezas de la app dibujadas en HTML y rotuladas como maqueta; las cuatro capturas reales que ya usa la web se reutilizan.
Por qué: sacar capturas nuevas del simulador es trabajo de la implementación y hay otra sesión de Yala viva en la Mini.
Alternativa descartada: segundo simulador ahora (permitido, pero no hace falta para elegir).

**D5 · ¿Qué secciones llevan propuesta?** → Las once del encargo más dos: «El hilo de la portada» (el orden de los
bloques) y «Yala en el navegador y el cierre». Por qué: el hero no se elige bien sin el orden, y Yala web llega en 2.4.

**D6 · ¿Qué se afirma de la app en las maquetas?** → Solo lo comprobado en el código de `2.3.1`; lo que el roadmap pone
en 2.3.1 o 2.4 va rotulado «en camino». Por qué: la web ya promete de más. Alternativa descartada: fiarse de la lista del encargo.

**D7 · ¿El selector de decisiones guarda dónde?** → En la base del artifact, escritura solo del dueño; sin sesión, la
página se lee igual y la elección se queda en el navegador. Por qué: así se lee su respuesta sin otra ronda de chat.

**D8 · ¿Precio, contenido de Pro y textos legales?** → No se proponen cambios: precio tal cual está en la web, las ocho
puertas reales, y lo legal como «decisión pendiente» donde una propuesta lo roza. Por qué: lo dice el encargo.

**D9 · ¿Idiomas?** → Maquetas en español neutro; cada propuesta dice qué cuesta en los 11 idiomas. Sin traducir.

**D10 · ¿PNG de las maquetas en el repo?** → Sí, uno por alternativa en tema oscuro, sacado de la misma página.
Por qué: el encargo pide HTML/PNG y el oscuro es el tema por defecto de la web. El claro se ve en la página.
