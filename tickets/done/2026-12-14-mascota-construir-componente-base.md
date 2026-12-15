---
id: 2026-12-14-mascota-construir-componente-base
status: done
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-15
card: YAL-447
source: "Pieza 1 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026, 20:40."
---

# Mascota Yala IA: la Gota como componente de la app y el (i) con mascota

Card: [YAL-447](https://linear.app/yala-pe/issue/YAL-447). Construcción completa: `tickets/backlog/2026-12-14-mascota-yala-construir.md`.

## Hecho cuando

- La Gota es un componente de SwiftUI con los 18 estados de «Cómo se mueve», compartible con YalaWidgets.
- Un interruptor maestro y tres por sitio en `AppPreferences`, encendidos de fábrica, con una sola función pública.
- Los (i) de `InfoHintButton` llevan la Gota en reposo; apagada la mascota, el (i) de siempre.
- Prototipo medido en el iPhone 14, con la regla de cuántas animadas a la vez.
- Textos en los 16 idiomas y pruebas en `YalaTests/Mascota/`.

## Resolución (2026-12-15)

### La API (lo que usan las otras diez piezas)

Todo vive en `Yala/App/DesignSystem/Mascota/`; la cabecera de `MascotaGota.swift` es la guía.

| Pieza | Para qué | ¿Va a widgets? |
|---|---|---|
| `MascotaGota(estado:lado:paleta:animada:sombra:encuadre:creceConTexto:)` | La vista. Quieta por defecto. Oculta a VoiceOver | Sí |
| `MascotaEstado` (18 casos) | Qué hace: reposo, bienvenida, primerRegistro, ayuda, pidePermiso, presupuestoPasado, error, sincronizando, hito, escucha, pensando, propone, loHizo, iaNoPudo, insigniaPro, invita, cuentaSinTomarPartido, cuentasClaras | Sí |
| `MascotaLado.chico / mediano / grande` | 28, 56 y 96 pt | Sí |
| `MascotaPaleta(cuerpo:)` / `MascotaPaleta(tema: theme)` | Colores: el cuerpo es el acento del tema; el resto, los tonos de las maquetas | La primera sí |
| `.mascotaContexto(.bienvenida)` | Quita el tope de 64 pt (bienvenida y vacíos a pantalla completa) | Sí |
| `.mascotaSinAnimar()` | Las mascotas de dentro se pintan quietas (listas, pantallas con otra animada) | Sí |
| `appPreferences.muestraMascota(en: MascotaSitio)` | La única pregunta antes de pintarla | No |
| `InfoAyudaEtiqueta()` | La etiqueta de un botón de ayuda: la Gota, o el «?» de siempre si está apagada | No |
| `ChispaYalaIA()` | La chispa; VoiceOver lee «Lo preparó Yala IA». No la apaga ninguna preferencia | No |
| `MascotaText.nombre / .chispa` | Textos (`Mascota.strings`) | No |

Sitios (`MascotaSitio`): `vaciosErroresCarga`, `presupuestosHitos` y `grupos` tienen interruptor propio; `ia`, `ayuda`,
`bienvenida`, `pro` y `avisosTutoriales` solo miran la maestra. Preferencias (en este dispositivo, sin sincronizar):
`mascotaVisible`, `mascotaEnVacios`, `mascotaEnPresupuestos`, `mascotaEnGrupos`; «Vaciar datos» las devuelve a fábrica.

Para llevar la Gota a YalaWidgets (pieza 8): añadir `MascotaEstado`, `MascotaPaleta`, `MascotaPose`, `MascotaDibujo`,
`MascotaReglas` y `MascotaGota` a la excepción de pertenencia del target. Compilan solos con el SDK (comprobado con
`swiftc -typecheck` sin la app).

### Cómo se dibuja

Un `Canvas` por mascota en el lienzo de 200 × 200 de las maquetas, con las coordenadas de `formas.py` y `yalittos.py`.
La animación es una función pura (`MascotaPose.en(_:segundo:)`) que traduce los `@keyframes` de las maquetas, dentro de
un `TimelineView` a 30 cuadros por segundo. Con «Reducir movimiento» se pinta la pose quieta con la cara del gesto.

### Medida en el iPhone 14 (iOS 27.2.1, Debug-Dev, arnés `-mascota-arnes`)

| Caso | Cuadros/s | Peor cuadro | CPU del proceso |
|---|---|---|---|
| 1 animada | 60 | 17 ms | 8 % |
| 11 animadas en una lista, quieta | 60 | 17 ms | 21–22 % |
| 11 animadas en una lista, desplazándola | 60 | 17 ms | 42–50 % |
| La misma lista con 1 animada, quieta | 60 | 17 ms | 2 % |
| La misma lista con 1 animada, desplazándola | 60 | 17 ms | 31–35 % |
| 11 animadas repintando a 60 en vez de 30, quieta | 60 | 17 ms | 42–43 % |
| Pantalla de los (i), todas quietas | 60 | 17 ms | 1 % |

Ningún caso perdió cuadros. Cada mascota animada cuesta ~2 % de CPU mientras se ve, y repintar a 60 duplica el gasto.
**Regla puesta en el componente (`MascotaReglas.animadasALaVez = 1`)**: una sola se mueve por pantalla, quieta por
defecto, y en listas `.mascotaSinAnimar()`. Rive no hace falta.

### Pruebas

`YalaTests/Mascota/MascotaTests`: cada estado se pinta quieto y en todo su ciclo, y se distingue de los demás (salvo
«Error sin culpar» y «Yala IA no pudo», que son el mismo dibujo en las maquetas); la pose de «Reducir movimiento» tiene
la cara del gesto; no anima con «Reducir movimiento» ni dentro de `.mascotaSinAnimar()`; la maestra apaga todos los
sitios y cada interruptor solo el suyo; las preferencias se guardan y «Vaciar datos» las devuelve a fábrica; en uso
nunca pasa de 64 pt y con texto de accesibilidad se esconde si no cabe; los textos en los 16 idiomas.

Capturas reales de Yala Dev (simulador, «Nuevo pago planificado» › «Cuándo»): antes y después en oscuro y claro, el
globo, texto grande y los 18 estados. Están en `~/Claude/entregas/2026-12-14-mascota-construir-componente-base/evidencia/`.

### Decidido sin consultar

- **El (i) con mascota es la variante A**: el círculo de hoy (22 pt, superficie del contenido) con la Gota en reposo,
  quieta, en lugar del «?». B (la Gota sola) y C (el «?» con la Gota en la esquina) están dibujadas en el arnés y en el
  artifact. En el globo, la Gota en reposo sustituye al icono `info.circle.fill`.
- **Tamaños**: chico 28, mediano 56 y grande 96 pt (las maquetas usan 34–51 pt en pantallas de uso y 85–90 en la
  bienvenida). Con texto grande la mascota crece con la letra hasta 64 pt y, con un tamaño de accesibilidad, si
  necesitaría más, se esconde. En la bienvenida no crece ni se topa. El (i) no crece: su círculo es de tamaño fijo, como hoy.
- **Las preferencias son de este dispositivo** (no se sincronizan), como «Mostrar ayudas», y «Vaciar datos» las borra.
- **La chispa no la apaga ninguna preferencia**: marca lo que hizo la IA.
- **Estados**: los 18 de «Cómo se mueve». «Presupuesto cerca» y «En pausa» de `formas.py` no entran.
- **Los tonos de los objetos** (papel, «?», campana, nube, balanza, PRO) son los de las maquetas y no siguen al tema;
  el cuerpo, las ondas de «escucha», la barra del presupuesto y la solapa del sobre siguen al acento del tema.
- **Repintado a 30 por segundo**, medido contra 60.
- **El arnés sustituye a la pantalla raíz** con `-mascota-arnes` (una línea `#if DEBUG` en `YalaApp.swift`): presentado
  encima, la bienvenida de Yala Dev sin sesión lo tapaba en el iPhone 14.

### Saltado o asumido sin preguntar

- **Accesorios de Pro** (chalina, chullo, lentes, audífonos, de `formas.py`): no entran; el encargo no los pide.
- **La Live Activity y los widgets no compilan todavía la Gota**: la pertenencia al target es de la pieza 8.
- **El área táctil del (i) es de 22 pt, no de 44**: así es hoy y se conserva tal cual.
- Ampliaciones fuera del `toca:`: `Yala/App/YalaApp.swift` (entrada del arnés, solo Debug), `Yala/Utils/DataWipeService.swift`
  y `YalaTests/DataWipeServiceTests.swift` (las cuatro claves en «Vaciar datos») y `qa/coverage/mascota-yala-ia.json`
  (área de cobertura nueva).

### Encontrado

- A 16 pt la Gota del (i) se lee por la silueta y los ojos; la boca casi no. A 22 y 24 pt, entera.
- La balanza de «Cuenta sin tomar partido» (gris de la maqueta) queda baja de contraste sobre fondo negro: a mirar en la
  pieza de Grupos.
- Con texto de accesibilidad, en «Nuevo pago planificado» la fila «Cada» pierde el «1» y «Mes» se parte en dos líneas
  (ya pasaba; no es de esta pieza).
- El «?» del hero y de las tarjetas del Panel y Estadísticas no es `InfoHintButton` (abre la hoja pedagógica
  `WidgetInfoButton`): lo llevan las piezas 9 y 10.

### Lección

Un arnés de medida que se presenta encima de la app depende del estado de la app: en el iPhone de pruebas la
bienvenida lo tapó. Sustituir la raíz lo hace independiente.
