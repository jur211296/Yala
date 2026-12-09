---
id: 2026-12-02-fluidez-panel-y-scroll
status: qa
qa-status: needs-device-testing
priority: high
area: "performance, panel, records, statistics, fab, planning, groups"
created: 2026-12-02
updated: 2026-12-02
source: "encargo «Fluidez del scroll en el Panel y las pantallas más pesadas» (2-dic-2026) · card `tablero-fluidez-del-scroll-en-2-4-panel-primero-optt` · lote L01 de 2.3.1"
---

# Fluidez del Panel y del scroll: un solo «+» y los cuatro frenos del informe

Jürgen nota una lentitud pequeña y constante al desplazarse, sobre todo en el Panel. El análisis del 2-dic
(`docs/analisis/flotante-vs-botones-hero/README.md`) dio cuatro frenos con nombre. Jürgen eligió la variante B: sin fila de
botones bajo el hero y un «+» siempre a la vista.

## Qué cambia para quien usa Yala

- **Panel, Registros y Estadísticas:** desaparece la fila de botones bajo el hero. Queda un solo «+» índigo, sólido y
  más pequeño, junto a la barra de pestañas.
  - Un toque abre una hoja con Manual, Voz, Imagen y Yala IA.
  - Mantenerlo abre un abanico de un cuarto de círculo: la opción bajo el dedo se resalta, las demás se apagan, y al
    soltar se ejecuta.
  - Sin Pro, Voz, Imagen y Yala IA salen atenuadas y con candado dorado.
- **Grupos:** el mismo «+», con la hoja «Nuevo gasto del grupo», que empieza por Gasto. «Nuevo grupo» queda solo en la
  barra de arriba.
- **Presupuestos y Pagos planificados:** vuelve su fila de botones bajo el hero y no hay nada flotante.
- **Hueco al final de cada lista:** baja al justo para un «+» (71 pt).
- **Alto que gana cada pantalla arriba** (iPhone 17 Pro, mismas semillas, desplazamiento del contenido bajo el hero
  medido en las capturas antes/después, igual en tres franjas):

  | Pantalla | Alto ganado |
  |---|---|
  | Panel | 60 pt |
  | Registros | 56 pt |
  | Estadísticas › Resumen | 56 pt |
  | Grupos | 68 pt |
  | Presupuestos, Pagos planificados | 0 (vuelve su fila, como pidió Jürgen) |

  Distribución, Tendencias y Registros de Estadísticas montaban la misma fila que Resumen. En sus capturas el contenido
  difiere entre antes y después y la comparación no casa, así que no hay cifra medida. Se espera la misma que Resumen,
  pero es una inferencia.
- **Más rápido:**
  - Entrar en Estadísticas › Resumen ya no recorre el historial entero por cada presupuesto: la nota de salud usa el
    índice por fechas, como el Panel.
  - Registros guarda «Tu dinero hoy» entre entradas.
  - Registros no recalcula el rango de fechas en cada repintado.
  - Con ninguna o una cuenta elegida, la selección de cuentas no lee las cuentas.

Las cifras no cambian: lo fijan los tests de paridad de `YalaTests/FluidezPanelScroll/`.

## Qué se probó

- `YalaTests` entero: 17.373 tests, verde tras ajustar los source-scan viejos.
- Tests nuevos:
  - `BotonMas/BotonMasTests`: el abanico elige la opción más cercana; los textos están en los 16 idiomas.
  - `FluidezPanelScroll/`: variante B, paridad de la nota Panel = Resumen, memoria de «Tu dinero hoy», rango de fechas
    una vez por generación, selección de cuentas.
  - `FabStackClearanceTests.compactClearance_*`.
- XCUITest del gate: las 28 clases que nombran el «+», la fila, Yala IA o el aviso de «Guardado» (lista en el PR).
  - Dos rojos arreglados:
    - El control de Presupuestos: el hueco de abajo bajó de 100 a 24 pt.
    - `test_date_scheduledPaymentsLink`: ya caía en 2.3.1.
  - El único caso que cae a veces lo hace por esperas de 60 s del simulador, que salen igual en la base: ticket
    `2026-12-02-xcuitest-esperas-de-60s-tras-escribir-el-monto`.
- Capturas antes/después de cada página con «+», en Pro y Free:
  https://claude.ai/artifact/RexcvTntFtASFkohqc4GBL

## Lo que no se midió en el iPhone, y por qué

Las dos pasadas con Instruments del 2-dic (A0 y A2, 15:43 y 17:00) **no dan veredicto**. En 20
minutos de traza la app pintó 1.429 fotogramas, y 45, 3 y 26 por minuto mientras tocaba «bajar rápido por el Panel». Los
deslizamientos del conductor (`device-mcp-cli swipe`) no llegaron: cada uno tardó ~15 s y casi ninguno movió la lista.
Por eso aquí no hay cifra de antes/después en el teléfono. El informe del 2-dic sigue siendo la medida de referencia de
los frenos.

## Guion para el iPhone 14 (Jürgen u otra sesión)

1. Instala Yala Dev desde esta rama y ábrela **sin argumentos de prueba**, con tus datos. Cronometra del toque al icono
   a que el Panel enseñe su saldo. Esto mide la card «Al entrar, el Panel se queda ~20 s en el esqueleto».
   - Esperado: notablemente menos de 20 s.
   - Si sigue cerca de 20 s, la card sigue abierta y hay que perfilar el arranque.
2. Desplázate deprisa arriba y abajo en el Panel, Registros y Estadísticas › Resumen.
   - Esperado: sin el «saltito» constante de antes.
   - Entrar en Resumen la primera vez no se queda congelado ~4 s.
3. Mantén el «+» del Panel y arrastra hacia Voz. Esperado:
   - el abanico se abre con una vibración;
   - Voz se resalta y las demás se apagan;
   - al soltar se abre Voz.
4. Tócalo una vez. Esperado: la hoja con las cuatro opciones; Yala IA entra en el chat.

## Fuera de este ticket

- Repetir E1–E4 con Instruments cuando el conductor funcione: `docs/analisis/flotante-vs-botones-hero/` explica cómo.
- `fabStackClearance` y `CircularPlusFAB` siguen en el código, sin usar o con dos usos (detalle de grupo y Compartido).
  Retirarlos es un cambio aparte.
