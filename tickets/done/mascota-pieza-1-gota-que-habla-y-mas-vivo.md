---
id: mascota-pieza-1-gota-que-habla-y-mas-vivo
status: done
priority: medium
area: design-system
created: 2026-12-19
updated: 2026-12-19
source: Encargo «Mascota 1/4: la Gota que habla y la Gota viva sentada sobre el «+»», card YAL-620 (https://linear.app/yala-pe/issue/YAL-620). Opciones 1A, 2A y 6C de la revisión profunda de la mascota (card YAL-618), aprobadas por Jürgen el 18-dic-2026.
---
# Mascota 1/4: la Gota que habla y la Gota viva sobre el «+»

Card: [YAL-620](https://linear.app/yala-pe/issue/YAL-620). Pieza base de la cadena; siguen
`mascota-pieza-2-vuelven-los-interrogantes` (3A), `mascota-pieza-3-ia-datos-y-chat` (4A + 5C) y
`mascota-pieza-4-habla-en-cada-pestana` (7A).

## Qué cambia para quien usa Yala

- **Sobre el «+» de Panel, Estadísticas, Registros y Compartido se sienta la Gota.** Respira, parpadea cada ~4 s y da
  un saltito cada ~12 s. Tocarla abre Yala IA directo (en Compartido, lo mismo que la opción «Yala IA» de su «+»: el
  reparto escrito). El «+» sigue abriendo su hoja. Con «Reducir movimiento», quieta; con la mascota apagada en Ajustes,
  o con Yala IA quitado del «+», no está. Sin Pro, lleva el candado y lleva a la mejora, como la opción de la hoja.
- **En la hoja y el abanico del «+», «Yala IA» es la Gota** en el círculo dorado, en vez de la chispa genérica. Mismo
  nombre, mismo sitio, mismos identificadores y mismo candado.
- **La pieza «la Gota te dice»** (`GotaQueHabla`): la Gota de 56 pt a la izquierda y un globo del color de las tarjetas
  con su cola. Todavía no sale en ninguna pantalla: la usan las piezas 2 a 4. Se ve en el arnés (Yala Dev con
  `-mascota-arnes -mascota-arnes-modo habla`).

## Paso 0

Las siete decisiones del encargo, en su sección «Paso 0» (cuerpo del PR).

## Decidido sin consultar

- **La Gota del «+» lleva el candado dorado pequeño cuando Yala IA es de Pro.** La maqueta 6C no lo dibuja; sin él, la
  Gota abriría la mejora sin avisar.
- **Mientras el abanico está abierto, la Gota sentada se aparta** (se funde y no recibe toques): ahí Yala IA ya es la
  Gota dentro del abanico.
- **La Gota de la hoja y del abanico va quieta.** 6A la dibuja viva, pero la regla vigente es una sola Gota animada por
  pantalla (la del «+»).
- **Con letra más pequeña que la de fábrica, la Gota que habla se achica en proporción** (49 pt con la más pequeña),
  como la regla de tamaños de hoy. Desde la de fábrica mide 56 y se topa en 64.
- **VoiceOver:** la Gota del «+» es un botón que se llama «Yala IA» (con «Función Pro» si lleva candado); la Gota que
  habla es decoración y su texto se lee «Yala IA: …».

## Saltado o asumido sin preguntar

- **Un fichero fuera del `toca:`: `Yala/App/Views/Groups/GroupsContainerView.swift`, una línea** (`esYalaIA: true` en la
  opción «Yala IA» del «+» de Compartido). El encargo pide que Compartido también tenga la Gota si usa el mismo
  `BotonMas`; esa marca es lo único que BotonMas no puede deducir solo. Ninguna sesión paralela toca ese fichero.
- **El movimiento nuevo de la Gota** (`MascotaRitmo`, `MascotaPose.vivaDelMas` y `saludo`) va en `MascotaGota.swift`
  porque ese fichero lo compila también la extensión de widgets.
- **Sin prueba de interfaz nueva**: lo que se ve se probó con capturas en el simulador y la lógica con pruebas
  unitarias; la Gota que habla aún no sale en ninguna pantalla real.
- **Compartido no se capturó**: usa el mismo `BotonMas` y la marca está fijada; las capturas son del Panel.

## Pruebas

- `YalaTests/Mascota/GotaQueHablaTests` (22 casos) y `MascotaTests` (13): 35 en verde en el simulador.
- Capturas de antes y después (Yala Dev, Debug-Dev, iPhone 17 Pro, tema Claro y Oscuro) en
  `capturas/2026-12-19-mascota-gota-que-habla/`: Panel, hoja del «+», abanico y el arnés.

## Lección

- `MascotaGota.swift` y `MascotaPose.swift` se compilan también en la extensión de widgets (excepciones del
  `project.pbxproj`): cualquier cosa nueva que use la Gota desde ahí tiene que vivir en esos ficheros o en otro
  compartido, no en una pieza solo de la app.
