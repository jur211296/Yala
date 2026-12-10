---
id: 2026-12-07-maquetas-conciliador-2-4
status: done
priority: medium
area: accounts
created: 2026-12-08
updated: 2026-12-09
source: Idea de Jürgen (26-nov-2026), lote P01 del roadmap 2.4. Diseño en docs/propuestas/conciliador-2-4/. Cards tablero-conciliador-automatico-de-estados-de-cue-shgd (diseño) y tablero-conciliador-2-4-construir-el-diseno-eleg-6c62 (construir)
---
# Conciliador: subir el estado de cuenta del mes y registrar lo que falta para cuadrar con el banco (2.4)

**Decidido por Jürgen el 9-dic-2026: «todo lo recomendado»** — resultado A1, entrada en la hoja de la cuenta, P2 (sin
Pro, la primera conciliación es gratis) y «Registrar» guarda directo. Las maquetas están en el artifact
https://claude.ai/artifact/YAjg7qtfXsTWNqrtuyKEY8 (fuente: `docs/propuestas/conciliador-2-4/index.html`). Construido
en el encargo `2026-12-09-conciliador-2-4-construir`; las decisiones menores de la construcción, en su Paso 0 y en el
cuerpo del PR.

## Qué cambia para la persona

- En la hoja de la cuenta (la que abre el Panel al tocar una cuenta), bajo «Así se forma tu saldo», una fila nueva:
  **«¿No cuadra con tu banco?»** · «Sube el estado de cuenta y Yala te dice qué falta».
- La fila abre **Conciliar con tu banco**: la cuenta ya elegida, el mes (por defecto el anterior) y dos tarjetas,
  «PDF del banco» y «Fotos o capturas», hasta 10 páginas. Pasa por el permiso de IA de siempre si aún no lo dio.
- Mientras lee: «Leyendo las 2 páginas», «Leí 32 movimientos», «Comparando con tus registros de noviembre».
- **Resultado (A1):** «Faltan N registros», con la línea «X coinciden · Y con otro monto · Z solo en Yala». Lo que
  falta va agrupado por día y **ya marcado**, como en «Esto leí»; tocar el nombre abre la edición (nombre y
  categoría). Debajo, «Monto distinto» (por defecto, usar el del banco), «Solo en Yala» (opción de moverlo a otra
  cuenta) y «Coinciden» plegado, con las parejas de nombre distinto («SUPERMERCADOS PERUANOS SA» → Plaza Vea).
- Abajo, fijo: **«Tu saldo terminaría en S/ X · El banco dice S/ Y»**, con «Cuadra» o «A S/ Z», que se mueve al
  marcar y desmarcar. Botones «A la Bandeja» y **«Registrar los N»**.
- Cierre: «Noviembre cuadra con tu banco» o «Quedó a S/ Z del banco», con la opción de ajustar el saldo por lo que
  quede. No hace falta cuadrar al 100 %.
- Estados: todo cuadra, sin registros ese mes (los 32 faltan), página ilegible (subir otra o seguir con lo leído),
  y el estado es de otra cuenta (••7710 frente a ••4821).
- **Pro (P2):** sin Pro, la primera conciliación es gratis; la siguiente abre la oferta («Conciliar con tu banco es
  de Yala Pro»), con el mismo molde que la foto.

## Qué se toca

- **Motor nuevo, lógica pura** en `Yala/App/Logic/Conciliador/`: recibe las filas leídas y los registros de esa
  cuenta en ese mes, y devuelve coincidencias, coincidencias con otro nombre, montos distintos, faltantes y «solo en
  Yala», más los tres saldos (banco, Yala, final según lo marcado). Empareja por monto (±0,01, la tolerancia de
  `InboxDuplicateCheck`) y fecha cercana; el nombre solo desempata. Cada fila del banco se usa una vez y cada
  registro de Yala también (conteo, no conjunto, como `ImportDuplicateLogic`).
- **Lectura:** reusa la de foto y archivo (`ImageVisionService`, `PDFPageImport`, `VisionDraftFactory`). Si hace
  falta otra instrucción para un extracto entero, es un cambio del gateway (lo despliega Dan). Antes, el ticket
  `pdf-statement-pages-without-currency-pick-no-account` (heredar la divisa entre páginas): sin él, las páginas sin
  divisa no encuentran cuenta.
- **Nombres:** al confirmar una pareja de nombre distinto, se guarda el alias en `MerchantMemoryService` para que la
  próxima vez salga con su nombre.
- **Vistas nuevas** en `Yala/App/Views/Accounts/Conciliador/`: carga, lectura, resultado y cierre. Las filas parten
  de las de «Esto leí» (`Views/Image/`); si hace falta, se extrae el componente común en vez de copiarlo.
- **Entrada:** fila en la hoja de la cuenta del Panel (`Views/Panel/AccountCardView.swift` y su hoja).
- **Guardar:** registrar directo con el alta normal; «A la Bandeja» crea borradores (`DraftService`) con origen
  propio. El ajuste final, con `InitialBalanceService.createAdjustment`.
- **Pro:** `ProFeature` nuevo en `FeatureGateService` con cupo de prueba de una conciliación, como `imageInput`.
- Textos nuevos en los 16 idiomas. Fechas: el mes es un intervalo que cierra en 23:59:59 (regla de fechas del
  `CLAUDE.md`).

## Criterios de aceptación

1. Desde la hoja de una cuenta se abre el conciliador con esa cuenta y el mes anterior ya elegidos.
2. Con un estado de cuenta de ejemplo (32 filas) frente a 27 registros, el resultado da 24 coinciden (4 con otro
   nombre), 6 faltan, 2 con monto distinto y 1 solo en Yala, y los tres saldos cuadran con la suma a mano.
3. Marcar o desmarcar cambia «Tu saldo terminaría en» en el acto; con todo resuelto dice «Cuadra».
4. «Registrar los N» crea N registros en esa cuenta, con nombre, categoría y fecha del banco; «A la Bandeja» crea N
   borradores. Volver a conciliar el mismo mes ya no los muestra como faltantes.
5. Un movimiento del día 1 a medianoche y uno del último día a las 23:59 entran en el mes; uno del día 1 del mes
   siguiente no.
6. Sin Pro, la primera conciliación funciona y la segunda abre la oferta; con Pro, no hay límite.
7. Página ilegible, otra cuenta, sin registros y todo cuadra se ven como en la maqueta.
8. Claro y oscuro, Dynamic Type hasta AX5 (la barra de saldo y los botones no tapan la lista) y VoiceOver.

## Pruebas previstas

- Unit: el motor con una tabla de casos (empates de monto, mismo monto en dos días, signo distinto, divisa distinta,
  bordes del mes, alias aprendido) y los tres saldos.
- XCUITest con un extracto sembrado (`-uitest-*` que inyecta filas leídas, sin IA): entrada desde la hoja, marcar y
  desmarcar con el saldo, registrar, y el cupo sin Pro.
- Device-QA en el iPhone 14 con Yala Dev: un PDF de estado de cuenta inventado (nunca uno real), de punta a punta.

## Fuera de este ticket

- Proponer el conciliador en la bienvenida para empezar con datos (card aparte de 2.4).
- Varios meses a la vez y tarjetas de crédito con ciclo de facturación.

## Cierre (9-dic-2026)

Construido en el encargo `2026-12-09-conciliador-2-4-construir` (PR contra `2.4`). Pruebas: 2 suites unitarias con
tabla de casos (21 mutantes, todos mueren), 5 XCUITest, capturas en claro, oscuro, Liquid Glass y AX5 en
`capturas/2026-12-09-conciliador-2-4/`, y device-QA en el iPhone 14 con la semilla (estado de cuenta inventado): resultado,
editar categoría, mover a otra cuenta, «Cuadra», registrar y la segunda pasada «Noviembre cuadra». La lectura real de
un PDF por el gateway es la misma de «Empieza con tu último mes» y no se volvió a probar en el teléfono.
