---
id: maquetas-revision-profunda-mascota-fable-mobbin
status: done
priority: medium
area: design-system
created: 2026-12-18
updated: 2026-12-18
source: Encargo «Revisión profunda de la mascota con referencias de Fable y Mobbin», card YAL-618 (https://linear.app/yala-pe/issue/YAL-618/revisar-a-fondo-la-presencia-de-la-mascota-con-fable-y-mobbin).
---
# Revisión profunda de la mascota: de botón a compañera

Card: [YAL-618](https://linear.app/yala-pe/issue/YAL-618/revisar-a-fondo-la-presencia-de-la-mascota-con-fable-y-mobbin).
Pedido de Jürgen del 18-dic-2026 (22:51): la mascota no se siente; volver a los «?», que la Gota hable en tamaño
protagonista a la izquierda en cada explicación, dato o salida de IA, y que el botón de Yala IA del «+» sea la Gota viva.

## Qué se entregó

- Artifact público: https://claude.ai/artifact/Ny8CfDeVuojwVs8vH9Kt3c. Fuente en
  `docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/` (`fuente/build.py` genera `index.html`).
- **Auditoría** con 23 capturas nuevas de Yala Dev (rama 2.4, Debug-Dev, simulador iPhone 17 Pro, tema de fábrica,
  datos sembrados): Panel, ayuda del (i), «+» (hoja y abanico), Estadísticas, Planificación, Bandeja (llena y vacía),
  chat, Compartido, vacíos, consejos, bienvenida e hito. Más una captura real con la mascota apagada
  (`-mascotaVisible NO`) para enseñar los «?» de vuelta.
- **Por qué no se siente**, medido en el código: 23 de los 48 lugares que pintan la Gota son un (i) de 18–22 pt; 0
  globos; 77 usos de la chispa genérica (`sparkles`) en 49 ficheros de pantallas, y la chispa propia `ChispaYalaIA`
  con 0 usos; al tocar la Gota de «Tu saldo hoy» la hoja de ayuda no la muestra.
- **Referencias** de Mobbin (19 descargadas, 5 más citadas): Fable (Scout se presenta grande y firma con cara y
  nombre; fuera del chat Fable no usa personaje), Duolingo, Ahead, GoHenry, Speak, Finch, Alan, Headspace, Me+,
  Yazio, Brainly, y Lloyds/Origin como contraejemplo de finanzas con chispa genérica.
- **7 decisiones A/B/C** dibujadas sobre tramos de captura real, con recomendación: 1A Gota de 56 pt a la izquierda
  con globo · 2A globo del color de las tarjetas · 3A vuelve el «?» y la Gota explica dentro de la hoja · 4A las
  salidas de IA salen de la Gota · 5C en el chat se presenta grande y firma con cara y nombre · 6C la Gota viva
  sentada sobre el «+» · 7A habla en cada pestaña. El artifact deja elegir y copiar la respuesta («1A 2A …»).
- **La Gota viva del «+»** animada en el artifact (respira, parpadea, salta cada ~12 s), con botón para probar
  «Reducir movimiento».
- **Pantalla por pantalla** con lo recomendado: Panel, Estadísticas, Planificación, Bandeja, Bandeja vacía, chat,
  Grupos y bienvenida.
- Verificado en Chrome headless a 390 px (dentro de un iframe; sin desborde horizontal) y a 1280 px en claro.

## Decidido sin consultar

- Las recomendaciones de las 7 decisiones (arriba); el porqué de cada una está en el artifact.
- Maquetas como pila de tramos de captura + pieza nueva intercalada; encima de la captura solo botones sobre botones
  (la Gota sobre el círculo dorado de Yala IA, o junto al «+») y nunca sobre texto. Lo nuevo va punteado en naranja.
- La Gota es el SVG de `docs/propuestas/2026-12-14-mascota-yala-fiel/fuente/formas.py` (importado sin tocarlo), del
  que `MascotaDibujo.swift` copió sus coordenadas; contrastada con la captura del arnés (`-mascota-arnes`).
- Textos nuevos en primera persona en la Bandeja («lo que apunté por ti») marcados como sugerencia.

## Saltado o asumido sin preguntar

- **Sin captura**: Primeros pasos (el mazo no salió con `-uitest-show-setup-deck` ni con perfil mínimo), Ajustes ›
  Yala IA (axe no llegó a los botones de la barra superior) y la hoja de permiso de avisos (solo sale dentro de un
  tutorial). Se describen desde el código y así lo dice el artifact.
- Capturas con `simctl` + `axe` y no con un conductor XCUITest, porque el encargo prohíbe tocar `YalaUITests/`.
- Device MCP no veía el simulador de esta sesión; no se usó el iPhone 14.
- Presupuesto de pruebas de interfaz: no se corrió ningún XCUITest; el simulador se usó ~30 min para capturas.

## Lección

- **Para capturar «cómo era sin la mascota», `-mascotaVisible NO` como argumento de lanzamiento basta**: la preferencia
  se lee de `UserDefaults` y el argumento no persiste. Sirvió para enseñar los «?» de vuelta con una captura real.
- **Un globo con `flex-wrap` y el texto a `flex-basis: 0` se aplasta a una palabra por línea** si a su lado va un
  enlace con `flex-basis: 100%`: los dos caben «en la misma línea» con el texto a ancho cero. Se vio solo al mirar la
  maqueta a 390 px; a ojo en el HTML no se nota.
- Al descargar referencias de Mobbin, emparejar cada `image_url` con su `id` del mismo resultado: una se cruzó (el
  consejo del perfil de Fable bajó la biblioteca) y solo se vio al mirar el artifact.
