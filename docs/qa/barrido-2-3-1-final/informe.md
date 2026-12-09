# Barrido QA profundo final de 2.3.1 (7-dic-2026)

**La subida final puede seguir: sí.** Ningún hallazgo frena la subida: los tres nuevos vienen de la 2.3 publicada o de
antes, y el más serio («Cerrar sesión» sin iCloud que confirme) ya está mejor en 2.3.1 que antes de su último lote.

Sesión en la Mini, 17:20–18:45 Lima. Un simulador a la vez y el iPhone 14 de pruebas en solo lectura.

## Qué código se barrió

`origin/2.3.1` a las 18:40 más la rama del PR del aviso del banco
([#1372](https://github.com/jur211296/Yala/pull/1372), con el CI todavía en marcha). La carpeta `Yala/` de ese árbol es
idéntica a la de `origin/2.3.1` más ese PR (comprobado con `git merge-tree`). Entraron todos los lotes del cierre:

| Lote | PR | Estado al barrer |
|---|---|---|
| Pruebas inestables del CI | [#1365](https://github.com/jur211296/Yala/pull/1365) | mergeado |
| CI y registro | [#1366](https://github.com/jur211296/Yala/pull/1366) | mergeado |
| Web y textos | [#1367](https://github.com/jur211296/Yala/pull/1367) | mergeado |
| Flujo de caja: la partida nombra su motivo (opción A) | [#1368](https://github.com/jur211296/Yala/pull/1368) | mergeado |
| Cierre de sesión y pruebas | [#1369](https://github.com/jur211296/Yala/pull/1369) | mergeado |
| Pulido | [#1371](https://github.com/jur211296/Yala/pull/1371) | mergeado |
| Aviso del banco que no llegaba a la Bandeja | [#1372](https://github.com/jur211296/Yala/pull/1372) | abierto, auto-merge, CI corriendo |
| Estadísticas, presupuesto desde Ajustes y glosario | [#1373](https://github.com/jur211296/Yala/pull/1373) | mergeado |
| Pago planificado con cuenta en el asistente y Bandeja al instante | [#1374](https://github.com/jur211296/Yala/pull/1374) | mergeado |

El PR #1372 llevaba 3 h sin ninguna corrida de CI. Con el visto bueno de Jürgen (opción A) se cerró y se reabrió para
dispararlo, y se le volvió a poner el auto-merge.

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Pagos planificados: asistente con cuenta, pago de hoy en la Bandeja | XCUITest `PagoPlanificadoCuentaYBandejaUITests` (2), `AsistentePagoPlanificadoUITests` (5), `AsistentePagoCompartidoUITests` (2) | 9/9 verde |
| Bandeja desde la notificación del banco | XCUITest `BandejaDesdeNotificacionUITests` (3) | 3/3 verde |
| Presupuestos por pasos desde Ajustes | XCUITest `PresupuestosEnElPanelAsistenteUITests` (2) | 2/2 verde |
| Guías («viven en Más») | XCUITest `GuiasSenalanBienUITests` (2) | 2/2 verde |
| Flujo de caja (partida con motivo), pulido | `FlujoPartidaMotivoCapturasUITests`, `PulidoLote231CapturasUITests` | saltadas por diseño (piden variables de captura); los cubren sus tests unitarios y las capturas de sus PR |
| Cerrar sesión (privada) | XCUITest `SignOutProgressScreenUITests` | **rojo 2/2 en la Mini** → hallazgo H1 |
| Recorrido entero de la app | conductor temporal (fuente: `ZZBarridoFinalRecorridoUITests.swift.txt`), semilla `realista` | Panel, Estadísticas, Presupuestos, Pagos planificados, Flujo de caja, Comparativa, Registros, Nuevo registro, Más, Ajustes: sin fallos |
| Compartido y grupos | conductor con semilla `grupos` | bien; «Te deben» cuadra: S/ 330,00 + $46,67 × 3,66 = S/ 500,81 |
| Tamaños | iPhone SE (3.ª gen.) y 17 Pro Max | bien; con texto XXL, Flujo de caja se lee entero; con el máximo de accesibilidad → hallazgo H2 |
| Temas | Liquid Glass (por defecto), Claro (`-userTheme 1`), Pro Max en oscuro | bien |
| Idiomas | Panel en en, ja y pt-BR | fechas, monedas y textos traducidos sin cortes; título sin nombre → hallazgo H3 |
| Ancho | iPad Pro 13 | Panel ancho bien; Flujo de caja **pendiente** (el conductor no encontró el chip de Reportes en el iPad) |
| Accesibilidad | auditoría del sistema (`performAccessibilityAudit`) en el formulario de registro y en Presupuestos | avisos de contraste sobre vidrio, áreas pequeñas de las flechas de período y textos recortados; ninguno nuevo de 2.3.1. VoiceOver no se conduce en el simulador |
| Fluidez | tres vueltas Panel → Estadísticas → Planificación con XCUITest, y en el iPhone 14 con los datos reales | sin trabas visibles ni degradación entre vueltas; las cifras de XCUITest incluyen su espera de reposo y no sirven de cronómetro fino |

### iPhone 14 · TestFlight 2.3.1 (4), cuenta real de Jürgen, solo lectura

- Flujo de caja cuadra con los datos reales. Noviembre: −36.108,18 + 41.812,28 − 27.192,72 + 31,73 = −21.456,89.
  Diciembre en curso: −21.456,89 + 16.275,33 + 6.043,87 − 10.922,88 − 17.134,19 − 109,33 = −27.304,09.
- Cambiar de pestaña con los datos reales responde sin trabas (1–3 s, contando la latencia Wi-Fi de la herramienta).
- «Falta entrar» enseña «S/ 6043.87» sin separador: es la regla del español (CLDR) de no agrupar cifras de 4 dígitos; el
  teléfono está en español. No es un fallo.
- **Datos de prueba creados en la cuenta real: ninguno.** Nada se modificó ni se borró.
- Lo que entró después de la build 4 (aviso del banco, pago de hoy en la Bandeja, partida con motivo, Estadísticas por
  tramos, asistente de presupuesto desde Ajustes) se verifica en el teléfono tras la subida.

### La card «in qa» de 2.3.1

- [CI: relanzar los jobs que GitHub no asigna](https://github.com/jur211296/Yala/pull/1366) → **done**. El 7-dic el
  relanzador repitió solo tres corridas con jobs sin runner, y la del push a 2.3.1 salió verde en el intento 2 sin
  intervención.

## Hallazgos

| # | Qué | Gravedad | Frena la subida | Desde | Card |
|---|---|---|---|---|---|
| H1 | «Cerrar sesión» sin iCloud que confirme: la pantalla «Quitando tus datos de este dispositivo…» pasa de 2,5 min y su prueba de interfaz cae en la Mini | media | **no** | antes de 2.3.1: sin el lote de cierre de sesión la app se congelaba (peor) | `tablero-cerrar-sesion-sin-icloud-que-confirme-qu-pwce` |
| H2 | Con el texto de accesibilidad máximo, el plan de Flujo de caja corta los importes y el aviso de presupuestos parte palabras | baja | **no** | 2.3 publicada | `tablero-con-el-texto-de-accesibilidad-maximo-el-7x57` |
| H3 | Sin nombre propio, el título del Panel mezcla idiomas («Usuario's Panel») | baja | **no** | antes de 2.3.1 | `tablero-sin-nombre-propio-el-titulo-del-panel-me-l6yc` |

Capturas: `capturas/21-cerrar-sesion-pantalla-mas-de-3-min.jpg` (H1), `capturas/15-…` y `16-…` (H2),
`capturas/17-ingles-panel.jpg` (H3). El detalle de cada uno está en
`tickets/done/2026-12-07-barrido-qa-2-3-1-final.md`.

## Tickets de `tickets/qa/` (fuera del alcance de este encargo: no se movieron)

Siguen los 13 que dejaron los barridos anteriores. Ninguno toca los lotes del cierre. Los que piden iPhone (legal con
Apple Pay real, límite de tarjeta entre dos equipos, fluidez con los datos de Jürgen) siguen en la tanda de Jürgen.
Los que ya tienen XCUITest del flujo (gastos hormiga, sugerencias de descripción, logos de suscripciones, Siri sin Pro)
pueden cerrarse en un barrido con ese alcance.

## Lo que queda para Jürgen

Nada lo bloquea. Tras la subida definitiva, en el iPhone 14 (5 min):

1. Abre la app con un movimiento del banco recién avisado: la Bandeja lo busca y lo abre, o dice que no llegó.
2. Crea un pago planificado `PRUEBA-` que empiece hoy: sale en la Bandeja sin cerrar la app. Bórralo.
3. Flujo de caja, diciembre: la fila de la partida del mes nombra su motivo.

## Pendiente con lo visto

- Flujo de caja en el iPad: el conductor no encontró el chip de Reportes; el Panel ancho se vio bien.
- Flujo de caja en inglés, japonés y portugués: el conductor navega por los nombres de las pestañas en español.

## Tiempo de pruebas de interfaz

~57 min en total: 45 del encargo más 15 que Jürgen aprobó para las últimas cuatro comprobaciones (cerrar sesión contra
la base, tema Claro, XXL en el SE y Compartido con iPad). La suite completa de interfaz no se corrió en local: la red de
cada lote es el CI de su PR. `YalaUITests/BarridoQA231Final/` queda vacía: el recorrido no fija ningún flujo
determinista nuevo.
