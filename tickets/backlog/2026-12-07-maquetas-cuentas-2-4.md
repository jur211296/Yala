---
id: 2026-12-07-maquetas-cuentas-2-4
status: backlog
priority: medium
area: accounts
created: 2026-12-07
updated: 2026-12-08
source: Pedido de Jürgen (7-dic-2026, sesión 8 de 8 de maquetas 2.4). Diseño en docs/propuestas/cuentas-2-4/. Lotes L12 y L13 del roadmap 2.4. Cards tablero-lote-l13-cuentas-analisis-y-presencia-zpfs, tablero-redisenar-por-completo-el-analisis-de-ca-453k, tablero-panel-ranking-de-comercios-y-reparto-del-rbgh, tablero-las-cuentas-se-ven-poco-darles-mas-prese-6zy9, tablero-lote-l12-cuentas-lista-y-formulario-0b85, tablero-ajustes-cuentas-lista-clara-con-el-nombr-s9eo, tablero-formulario-de-cuenta-vista-previa-en-viv-d97y y tablero-cambiar-la-divisa-de-una-cuenta-con-much-6hkk. Recoge tickets/backlog/accounts-need-more-visibility-in-the-ui.md, accounts-settings-list-redesign.md, account-form-redesign.md y account-currency-conversion-overlay-has-no-ceiling.md
---
# Cuentas en 2.4: presencia en el Panel, análisis, lista, formulario y divisa

**Espera la elección de Jürgen.** Las maquetas están en el artifact https://claude.ai/artifact/WoToKo1BUuHmNW3pPDvf1P (fuente:
`docs/propuestas/cuentas-2-4/index.html`). La elección se guarda en su base, colección `decisiones`, un documento por
tema con `opcion`, `nota` y `cuando`: `propuesta` (A1…C2), `panel`, `analisis`, `lista`, `lote`, `formulario`,
`divisa`, `widgets`, `pro`.

Este ticket describe la **recomendación: B1 con lo nuevo gratis**. Si Jürgen elige otra cosa, se reescriben las
secciones afectadas antes de encolarlo. Lo que no conteste se construye con lo recomendado.

## Qué cambia para la persona (B1)

1. **Las cuentas, siempre a la vista** (`panel`). Bajo «Tu saldo hoy», una franja «Tus cuentas · N» con una ficha por
   cuenta (icono, nombre y saldo) que se desliza en horizontal. No se pliega y mide lo mismo con 2 cuentas que con 15,
   así que el resto del Panel no baja. «Todas ›» abre Ajustes › Cuentas. Sustituye al bloque plegable de «Tus finanzas»
   con su chevron y su carrusel de tarjetas grandes.
2. **Las tarjetas de crédito dicen lo que se debe.** En la franja y en la lista, el saldo de una tarjeta se lee como
   deuda, con «41 % del límite» debajo cuando tiene límite.
3. **Un widget nuevo en el Panel, «Tu gasto del mes»** (`widgets`), con dos vistas: «Dónde gastas» (ranking de
   comercios: compras, monto y % del gasto) y «Con qué cuenta» (reparto del gasto por cuenta). Se ordena y oculta como
   los demás widgets.
4. **El análisis de una cuenta es el Panel de esa cuenta** (`analisis`). Tocar una ficha abre su análisis con las
   mismas piezas del Panel, filtradas a la cuenta y en el mismo orden: saldo, tendencia, entradas y salidas, gasto por
   categoría, gasto por día, el gasto más grande y los últimos registros, más «Dónde gastas con esta cuenta». Selector
   de período (este mes, 3 meses, año) y «Editar» arriba.
   - **Ahorro:** la curva del saldo y lo que entró y salió.
   - **Crédito:** cuánto se debe, el límite, lo disponible y el % usado, en lugar del saldo.
   - **Efectivo:** sin comercios cuando no los hay; en su lugar, las categorías.
   - **Vacía:** el análisis explica que aún no hay registros y ofrece añadir el primero.
5. **Ajustes › Cuentas, clara** (`lista`, diseño del 3-oct). Arriba, cuántas activas y el total en la divisa preferida.
   Cada fila: icono con el color, nombre, tipo y saldo (en otra divisa, también el equivalente). **Tocar una cuenta abre
   la cuenta, no el formulario.** Debajo: Colecciones de cuentas, Cuentas del sistema y Archivadas.
6. **Desarchivar varias a la vez** (`lote`). En Archivadas, «Seleccionar», marcar y «Desarchivar», como en la Bandeja,
   con un aviso que deja «Deshacer». Con el plan gratis, si desarchivar supera las 4 cuentas activas,
   se dice antes y se ofrece Pro.
7. **Formulario con vista previa y color** (`formulario`). Arriba, la ficha tal como saldrá en la franja; cambia mientras
   se escribe el nombre, se elige tipo o color. El color vuelve al formulario. «Corregir el saldo» parte de «Según Yala»,
   pide «¿Cuánto tienes de verdad hoy?» y enseña la diferencia mientras se escribe («Tienes menos de lo que Yala cree:
   quizá falta anotar un gasto») y el saldo con el que queda la cuenta, antes de guardar.
8. **Cambiar la divisa con salida** (`divisa`). Antes de convertir se avisa si no hay conexión y no se empieza. Durante
   la conversión, progreso real por pasos (tasas, «Convertir 412 registros», guardar), tiempo que falta y **Cancelar**; cancelar deja
   la cuenta como estaba. Al terminar, el resumen. Cierra `account-currency-conversion-overlay-has-no-ceiling`.
9. **Pro** (`pro`, recomendado): lo nuevo es gratis —el análisis de hoy ya lo es—. Pro sigue siendo más de 4 cuentas
   (`FeatureGateService`, `.accounts` = 4).

## Lotes

- **Lote 1 (M) · presencia y análisis (L13).** Franja en el Panel (`Yala/App/Views/Panel/PanelAccountsSection.swift`)
  y el widget «Tu gasto del mes» junto a los demás (`Yala/App/Views/Panel/Sections/`), con su sitio en el orden de
  widgets. Análisis de la cuenta rehecho sobre las piezas del Panel con un filtro de cuenta
  (`Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift`, `Yala/App/Views/Accounts/AnalisisCuenta/`). El ranking de
  comercios y el reparto por cuenta se calculan en un solo sitio que usan el Panel y el análisis. **Pasa por el revisor
  con checklist** (dinero: totales por cuenta y divisa, período con el `-1s` de `CLAUDE.md`).
- **Lote 2 (M) · lista y formulario (L12).** `Yala/App/Views/Settings/AccountsSettingsListView.swift` (lista, total,
  tocar abre la cuenta, Archivadas con selección), `Yala/App/Views/Accounts/AccountFormView.swift` y
  `AccountFormComponents.swift` (vista previa, color), `AccountLineBalanceEditor.swift` (corregir el saldo explicado).
- **Lote 3 (S) · divisa.** `Yala/Services/AccountCurrencyMigrationService.swift` y `ExchangeRateService.fetchRates`
  reportan progreso y aceptan cancelar; guard de red antes de empezar; la pantalla de conversión. **Pasa por el revisor
  con checklist** (dinero y sincronización: cancelar no deja la cuenta a medias en ningún teléfono).

Textos nuevos en su `.strings` propio, 16 idiomas.

## Criterios de aceptación

- Con 2, 6 y 15 cuentas, la franja mide lo mismo y Tendencias empieza a la misma altura del Panel.
- El saldo de cada ficha cuadra con el de la cuenta en Ajustes y en su análisis, también en otra divisa.
- El análisis de una cuenta suma lo mismo que el Panel filtrado a esa cuenta en el mismo período, con el día 1 a
  medianoche dentro de un solo mes.
- El ranking de comercios suma el gasto del mes; el reparto por cuenta suma el gasto del mes.
- Tocar una cuenta en Ajustes abre la cuenta; el formulario solo se abre con «Editar».
- Desarchivar 3 cuentas y tocar «Deshacer» las deja archivadas otra vez. Con el plan gratis no se pasa de 4 activas.
- La vista previa del formulario cambia en cada tecla, tipo y color; el color se guarda y se ve en la franja.
- Cancelar una conversión de divisa a mitad deja la cuenta y sus registros como estaban. Sin conexión, no empieza.

## Pruebas previstas

- Unit: ranking de comercios y reparto por cuenta (divisas mezcladas, registros sin comercio, transferencias fuera);
  filtros del análisis por período con la medianoche del día 1; límite del plan gratis al desarchivar en lote;
  conversión que se cancela a mitad (nada guardado) y sin red (no empieza).
- XCUITest: franja con 2 y 15 cuentas (semilla nueva con 15 cuentas y 4 archivadas); tocar una ficha abre su análisis;
  widget con sus dos vistas; Ajustes › Cuentas abre la cuenta; Archivadas › Seleccionar › Desarchivar › Deshacer;
  formulario con vista previa y color; conversión con progreso y Cancelar.
- Device-QA en el iPhone: convertir una cuenta con años de registros y cancelar a mitad; el otro teléfono la ve igual.

## Fuera de alcance

- La sección siempre abierta que crece (A) o el plegable (C), salvo que Jürgen las elija.
- Elegir «la tasa de hoy para todo» al convertir (C): es una decisión de datos aparte.
- Colecciones de cuentas: siguen como están (`tickets/backlog/account-collections.md`).
