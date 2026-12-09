# Dirección de diseño del rediseño de yala-app.pe (4-dic-2026)

Jürgen pidió «lo menos IA posible»: diseños originales, sin cards genéricas, degradados morados, íconos en
círculos, rejillas de tres columnas iguales ni textos de relleno. Esta nota dice qué se leyó, qué reglas salen
de ahí, qué se decidió no hacer y por qué. La hoja que lo implementa es `Web/src/styles/v4.css`.

## La idea en una frase

**La web se arma con lo que solo Yala tiene: la app filmada, sus importes, sus horas y su barra.** Lo demás es
tipografía grande, campos de color lisos y listas con filete.

## Qué referencias se usaron

Leídas el 4-dic (lo medido se distingue de lo inferido en cada regla):

| Fuente | Qué aportó |
|---|---|
| Skill `frontend-design` (copia del plugin oficial) | Elegir una dirección antes de escribir; gastar la audacia en un solo sitio; nada de eyebrows ni de flechas pegadas a cada enlace |
| Skill `app-designer-pro` (`slop`, `type`, `layout`, `color`, `finish`, `motion`, `copy`, `imagery`) | La lista de delatores, la escala tipográfica, el ritmo de espacios, las duraciones de movimiento y las tres pruebas de cada frase |
| Skills `video-shotcraft`, `ai-product-video` y `remotion-*` | La UI se filma, no se dibuja; ritmo lento; el texto no se hornea en el clip si hay idiomas |
| `marketing/marca/README.md` | Fondo navy liso, sin degradados ni brillos (regla de Jürgen, 13-oct); formas planas: barra, disco, traza; una palabra con barra por pieza |
| `docs/planning/BRAND-VOICE.md` | Tuteo, español neutro, nunca regañar; «registro», «moneda», «saldo» |
| `Web/REVISION-WEB-UX-A11Y-2026-09-03.md` (§5 y §11) | WCAG 2.2 AA como piso, los tokens de contraste ya medidos, fuentes propias sin Google, LCP como deuda abierta |
| `Web/REDISENO-WEB-2.0.md` | Sigue vigente: sin librerías de interfaz, CSS y JS propios. Su cristal, su aurora y su marquesina ya estaban derogados |
| La app (`YalaTheme.swift`, `DesignTokens.swift`, `RecordRowView.swift`) | Importes en la redonda del sistema; Bricolage Grotesque ExtraBold en la bienvenida; «debes» en rosa y «te deben» en verde |
| 16 artículos de 2026 sobre «AI slop» en webs (ocho de sep. a dic.) | Los delatores con datos: fuente de sistema o Inter para todo (60 % de 120 páginas), tres o seis tarjetas iguales (63 %), una palabra del titular en color (52 %), píldora sobre el H1 (51 %), el mismo fade-up en cada sección (51 %) |

**No estaban en esta Mac:** `emil-design-eng`, `better-ui`, `better-layout`, `better-typography`,
`better-accessibility` y `web-design-guidelines` son enlaces rotos a `~/.agents/skills/`. Lo de movimiento y
accesibilidad sale de `app-designer-pro` y de la revisión del 3-sep. Los posts de X no se pudieron abrir (piden
pago): de X solo hay resultados de búsqueda, sin leer.

Fuentes web leídas: Capital & Compute, «How to Fix AI Slop in Web Design, Tell by Tell» (25-sep-2026); Keith Loh,
«20 Signs a Website Was Made by AI» (7-oct); Jenny Ouyang, «How to Stop Your Website From Looking Like AI Slop»
(28-oct, 120 páginas medidas); wiki de `ux-skill`, «Anti AI slop ban list» (11-nov); dixi.agency, «Why AI Websites
All Look the Same» (datos del 17-nov); Carlos Sánchez, «Slopstrap» (22-nov, en español); studiokalex y Forwardmade,
tendencias para 2027 (sep. y nov.); Adrian Krebs, 1 590 sitios puntuados (abril).

## Las reglas que aplica la web

**Tipografía**
- Tres voces, cada una con un papel. Titulares: Bricolage Grotesque 800, la misma de la bienvenida de la app.
  Texto: la fuente del sistema, que en iPhone y Mac es SF, la de la app. Importes y horas: la redonda del sistema
  con cifras tabulares, como en la app.
- Sale Inter: es el primer delator y no es de la app. De paso son 267 KB menos de fuentes.
- Saltos grandes de escala: un titular de hasta 176 px junto a texto de 17. Titulares apretados (−3,5 % a −4,5 %).
- Sin eyebrows en mayúsculas. Donde hacía falta una etiqueta, va un dato: la hora en «Un día con Yala», el plan
  («Gratis», «Pro») en cada camino de la Bandeja.

**Composición**
- Nada de tarjetas iguales. Se agrupa con espacio y con filetes. Solo llevan contenedor los objetos reales: un
  registro de la Bandeja y una boleta.
- «Tres maneras de compartir» no son tres tarjetas: es un selector con un solo escenario.
- Columnas desiguales (7+5, 8+4) y titulares a la izquierda. Los campos de color van a sangre y un teléfono
  rompe el borde entre dos bloques.
- Los pasos numerados solo aparecen donde hay una secuencia real (las guías y las páginas por función).

**Color**
- La paleta de la app y de la marca, sin tocar: navy `#0F172A`, índigo, rosa, teal. Fondos lisos.
- El índigo es solo para acciones. El rosa aparece una vez por página: la barra bajo «hiciste.».
- Un campo teal para Compartido y uno índigo para lo que es Pro. Iguales en claro y en oscuro.
- La única sombra es negra y separa el teléfono del fondo.

**Imagen y video**
- La imagen es la app real, filmada o capturada en el simulador con datos de ejemplo. Ninguna ilustración,
  ningún 3D, ningún emoji.
- El teléfono está quieto y de frente. Sin giros, sin reflejos, sin cursor.
- Cada medio existe en claro y en oscuro, y en español y en inglés. Sigue el tema que muestra la web, que puede
  no ser el del sistema.
- Los clips son mudos, cortos, con póster, sin precarga y solo corren cuando se ven. Todos se pueden pausar.

**Movimiento**
- Un momento orquestado: el borrador que «llega» a la Bandeja al elegir un camino (320 ms, sin rebote).
- No hay aparición al hacer scroll en ninguna sección.
- El selector de Compartido avanza solo cada 9 s, con botón de pausa; se detiene al tocarlo y no se mueve con
  `prefers-reduced-motion`.

**Texto**
- Cada frase pasa tres pruebas: se la dirías a un amigo, no sirve con el nombre de un competidor y se puede
  señalar en la app.
- Las palabras de la app: Bandeja, Compartido, guardar, registro.
- Ejemplos irregulares y de aquí: S/ 27.30 en Starbucks, Yape, Plin, La Mar.
- Sin rayas largas, sin «sin esfuerzo», sin tríadas de adjetivos.

**Accesibilidad (piso WCAG 2.2 AA)**
- Contraste medido de cada par texto/fondo en los dos temas y en los dos campos de color (anotado en `v4.css`).
- Foco visible de 2 px en todo lo que se puede tocar; objetivos de 44 px o más.
- El video y el selector cumplen «pausar, detener, ocultar». Sin JavaScript la página se lee entera.
- Cada medio lleva texto alternativo en su idioma. Las pestañas se manejan con flechas.

## Qué se decidió no hacer, y por qué

| No se hizo | Por qué |
|---|---|
| El tablero de funciones en cards (alternativa A de Funciones) | Jürgen: parece hecho por IA. Es además el delator más repetido (63 %) |
| Fondo crema con serif y grano | Es el molde nuevo: salir del morado para caer ahí es cambiar un default por otro |
| Cambiar la paleta | Es la de la app y el encargo la fija. La diferencia viene de la tipografía, la composición y la app filmada |
| Quitar el rosa de «hiciste.» | «Una palabra del titular en color» es un delator, pero esta es la firma de la marca en redes, con su barra. Se queda, y es la única |
| Animar la entrada de cada sección | Es el delator de movimiento más repetido y no dice nada del producto |
| Dibujar la interfaz en HTML para ilustrar | La app se filma. La única pieza dibujada es el registro de ejemplo de la Bandeja, que copia la fila real |
| Íconos de línea para cada función | No hay un ícono decorativo en la portada. Los de la app aparecen dentro de sus capturas |
| Seguir el tema del sistema por defecto | El oscuro por defecto es una decisión previa del dueño. El selector de tema pasa al pie |
| Capturar los símbolos de SF para usarlos en la web | Su licencia no cubre el uso fuera de apps de Apple |

## Tres choques que quedaron resueltos así

1. **La marca en redes usa una píldora en mayúsculas sobre el titular.** En la web no se usa: es el delator del
   51 %. Las etiquetas de plan son palabras en un recuadro pequeño, no píldoras sobre el H1.
2. **La voz de marca permite emojis y exclamaciones.** En la web no hay ninguno: se leen como voz de máquina.
3. **La regla de marca del 13-oct prohibía nombrar «la cuenta en la nube» y el conector de Claude.** Las
   elecciones del 4-dic para las secciones 4 y 8 son posteriores y la 2.3 ya está publicada: se nombran.
