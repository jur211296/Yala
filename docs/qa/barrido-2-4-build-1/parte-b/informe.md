# Barrido QA de 2.4, parte B: ventas en cuotas y lo que puede romper alrededor

11-dic-2026 · Mini · simulador iPhone 17 Pro (iOS 27.2) · Yala con semilla `grupos` + `-uitest-seed-person-loans`.

**La subida puede seguir (parte B): no**, porque editar una venta en cuotas guarda el precio multiplicado por 100 en
cualquier teléfono con región de punto de miles (Brasil, Argentina, Colombia, Chile, España, Alemania, Italia…), y la
TEA de una compra en cuotas tiene el mismo fallo. Es dinero mal guardado, sin aviso, en una acción común. El arreglo es
de dos líneas: cuando entren, la parte B pasa a «sí».

## Sobre qué código

- PR de ventas en cuotas: https://github.com/jur211296/Yala/pull/1436, mergeado en `2.4` a las 12:16 (Lima). Se barrió
  la punta del PR, que ya contenía `origin/2.4`; tras el merge, `git diff` entre lo barrido y `origin/2.4` en `Yala/`,
  `YalaTests/` y `YalaUITests/` sale vacío: es el mismo código.
- Artifact visual: https://claude.ai/artifact/TrirFGUei54y1kBj4RGKUk
- Despliegues pendientes de Dan (del cuerpo del PR, nada aplicado): DDL `qa/cloud/ventas_cuotas_2_4_columns.sql`
  primero en staging y luego en producción → Worker v18 (`npm run deploy:staging` / `deploy:production`) → comprobar
  `"manifestVersion":18` en `/config` → **esquema de iCloud Production con los cinco `CD_ScheduledPayment.CD_sale*`
  antes de subir a TestFlight un build que los escriba**. Lo que depende de esto (las ventas por Modo Nube entre dos
  teléfonos) queda «espera despliegue de Dan»; no es un hallazgo de la app.
- La parte A corría a la vez en la Max y todavía no tenía informe: no hay hallazgos suyos que cruzar. Se buscó en el
  tablero antes de crear cada card.

## Qué se probó

Un conductor XCUITest temporal (`BarridoVentasConductorUITests`, no se commitea: `YalaUITests/BarridoQA24/ParteB/` queda vacía, porque el flujo de alta y cobro ya lo fija `VentasEnCuotas24UITests` y la prueba del ×100 la escribe quien lo arregle) recorrió, en cada variante:

1. Cuotas › «Ventas · te pagan» vacío.
2. Alta de `PRUEBA-bici` (S/ 900, 6 cuotas, sin persona, cobro en la cuenta en soles).
3. Alta de `PRUEBA-tele` (S/ 1,000, 6 cuotas, primera cuota el mes pasado): sale «Atrasada · 10 días» y el hero
   «Te pagan en diciembre S/ 166.67 · incluye S/ 166.67 atrasados · te falta cobrar S/ 1,900.00».
4. Detalle de la atrasada → «Cobré» → «Te falta cobrar 833.33», cuota 1 «cobrada».
5. «Editar» el título → `PRUEBA-tele-2` en el detalle y en la lista.
6. Planificados: la sección «Por cobrar · ventas» con las dos ventas, y la lista general sin repetirlas.
7. Panel y Estadísticas abren sobre los mismos datos.
8. Borrar la venta con un cobro: pregunta «Borrar solo lo que falta / Borrar todo, también los cobros»; la otra se
   borra sin preguntar. Acaba en el vacío.

| Variante | Resultado | Tiempo |
|---|---|---|
| es-419 (es_PE), oscuro | pasa entero | 3 min 18 s |
| en (en_US), claro | pasa entero | 3 min 16 s |
| pt-BR (pt_BR), oscuro | pasa, pero **el precio editado queda ×100** (hallazgo 1) | 3 min 7 s |
| ja (ja_JP), claro | pasa entero | 3 min 4 s |

Total de pruebas de interfaz: unos 13 minutos.

## Hallazgos

### 1 · Editar una venta en cuotas multiplica el precio por 100 con región de punto de miles — alta, **frena la subida**

- Card: `tablero-al-editar-una-venta-en-cuotas-el-precio-4k4k`.
- Medido en pt-BR: venta de S/ 1.000,00 en 6. «Editar», solo el título, guardar → «Falta receber S/ 99.833,33»,
  cuotas de S/ 16.666,67, total S/ 100.000,00. El formulario ya lo enseñaba antes de guardar: el campo dice «1000.00»
  y «Parcela S/ 16.666,67» (`_capturas/pt-BR-oscuro-07-editar.jpg`, `-08-detalle-editado.jpg`).
- Causa: `VentaCuotasEditorView` rellena el precio con `String(format: "%.2f", locale: en_US_POSIX)` («1000.00») y lo
  vuelve a leer con `AmountInputHelper.parseDecimal`, que usa la región del teléfono y quita el «.» como separador de
  miles.
- A quién le pasa: a la región del teléfono, no al idioma de la app. Perú (es_PE) no; Brasil, Argentina, Colombia,
  Chile, España, Alemania, Italia sí. Francia no (miles con espacio).
- Contra lo publicado: no existe en 2.3.1 (ventas en cuotas es nueva en 2.4). Entra con el PR de ventas en cuotas.

### 2 · Editar una compra en cuotas con intereses multiplica la TEA por 100 — alta, **frena la subida**

- Card: `tablero-al-editar-una-compra-en-cuotas-con-inter-8pux`.
- Mismo molde en `CompraEnCuotasEditorView.cargar()`: la TEA se rellena «65.00» y se lee 6500 % en las mismas
  regiones; al guardar, las cuotas se recalculan con esa tasa.
- **Inferido del código**, no conducido en el simulador: es el mismo camino que el hallazgo 1, que sí se midió.
- Contra lo publicado: no existe en 2.3.1. Entra con Cuotas 2.4 (lote P04), ya en `2.4`.
- Las otras tres apariciones de `%.2f` con `en_US_POSIX` (`BalanceCalculatorInputLogic`, `BandejaIALogica`,
  `MontoDelBotonGuardar`) se revisaron y están bien: o tienen su propio lector con punto, o no se vuelven a leer.

### 3 · La curva proyectada del Panel y de Estadísticas toma la venta como ingreso mensual fijo — baja, no frena

- Card: `tablero-la-curva-proyectada-del-panel-y-estadist-a5df`.
- El Flujo de caja saca las ventas (`VentasEnFlujo.sinVentas`) y las mete cuota a cuota; `ProjectedFlowBuilder` no, y
  usa el pago planificado de la venta, cuyo monto es lo que falta de la cuota en curso. Tras «Una parte» de 150 de una
  cuota de 300 proyectaría 150 cada mes que queda.
- **Inferido del código**, no medido en pantalla. No cambia el saldo de hoy.

### Ya reportado por la sesión de construcción (no es card nueva)

- «Te deben por ventas» no se pinta en el Panel (criterio 10). La sesión de ventas lo dejó en su PR como decisión
  pendiente de Jürgen.

## Destino de cada item

### Pasa a done

| Item | Motivo | Evidencia |
|---|---|---|
| — | La card de ventas en cuotas no pasa a done: su prueba falló (hallazgo 1) y sigue en qa | — |

### Lo que se queda

| Item | Qué lo retiene |
|---|---|
| Card «Ventas en cuotas» (`tablero-ventas-en-cuotas-lo-que-te-pagan-en-cuot-nbvk`) | Falla en el simulador (hallazgo 1): sigue en qa hasta el arreglo |
| Una venta con persona entre dos teléfonos | Filtro doble: sincronización (grave) y dos dispositivos con la misma cuenta (el simulador no lo monta). La parte de Modo Nube además espera el despliegue de Dan. Guion abajo |

### Lo que no va al iPhone, y por qué

- **El aviso de las 9:00 y Bandeja › Avisos** (guion del ticket de ventas): un aviso que no llega no pierde datos, así
  que no pasa el filtro doble. Lo fijan `cuotaVencidaQuedaEnLaBandeja` y `cuotaNoVencidaOCobradaNoVaALaBandeja`, con
  mutante. Se puede correr si Jürgen quiere, pero no hace falta para subir.
- **iPhone chico, texto XXL y VoiceOver en el alta**: accesibilidad y tamaños, criterio de Jürgen (done sin probar). La
  sesión de construcción dejó capturas en claro, oscuro y AX5.
- **Con persona (Diego), cobro parcial y la ficha**: lo fija `VentasEnCuotas24UITests`, que pasó en el gate del PR.
- **Regresión de Cuotas, Planificados, Compartido, Flujo de caja, Estadísticas y recordatorios**: el gate del PR corrió
  las 25 clases de interfaz de lo tocado (41 pasan, 22 saltadas por diseño, 0 fallos) y 18.819 unitarias sobre el
  mismo código. El conductor de este barrido pasó además por Planificados, Panel y Estadísticas con ventas dentro, en
  cuatro idiomas, sin fallos.
- **iPhone 14 con TestFlight**: tiene 2.3.1, sin ventas en cuotas. No se tocó.

## Guion para Jürgen: una venta con persona en dos teléfonos (Yala Dev)

Hace falta: dos aparatos con Yala Dev y la **misma cuenta de iCloud** (por ejemplo, el iPhone 14 y un iPad). Unos 10
minutos. No bloquea la subida.

1. En el primero: Planificación › Cuotas › «Ventas · te pagan» › «＋ Compra o venta en cuotas». Título
   `PRUEBA-dos`, precio 600, 3 cuotas, «¿A quién?» una persona con la que tengas un grupo de dos (es lo único que ofrece hoy). «Guardar venta».
2. En el segundo, abre Planificación › Cuotas › «Ventas · te pagan»: tiene que salir `PRUEBA-dos` con «faltan 600.00».
3. En el segundo, entra a la venta y toca «Una parte»: 100.
4. En el primero: la venta dice «faltan 500.00», y en Compartido › Personas, la ficha de esa persona tiene «Ventas en
   cuotas» con el mismo número.
5. Borra la venta con «Borrar todo, también los cobros» y comprueba que desaparece en los dos.

Por Modo Nube (en vez de iCloud) solo tiene sentido después del despliegue de Dan (Worker v18).

## Datos de prueba

Todo en el simulador, con la semilla de pruebas. En el iPhone 14 y en la cuenta real no se creó nada. `PRUEBA-bici` y
`PRUEBA-tele` se crearon y se borraron en cada corrida; el simulador se apagó al cerrar y su contenedor de pruebas se reinicia en cada corrida.
