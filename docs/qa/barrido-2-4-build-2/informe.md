# Barrido QA de 2.4 antes de la build 2 (13-dic-2026)

**La subida puede seguir: sí**, porque no hay ningún hallazgo grave de la app que venga de 2.4: lo nuevo desde la
build 1 pasa sus pruebas en el árbol integrado y en el simulador, y el bloqueante de la build 1 (precio ×100 al editar)
está arreglado y fijado. Una condición que mide la subida, no la app: el rojo del job `gateway` (YAL-427) frena los PR
de la identidad de la Live Activity (#1465 y #1466); si siguen fuera, la build 2 sale sin ella.

Sesión en la Max, 18:35–20:10 Lima. Card YAL-422. Artifact visual: https://claude.ai/artifact/NmtCYwewKhHV17mNfK82ap

## Paso 0: qué código se barrió

- `origin/2.4` en `0ba37f412` (PR #1441 a #1464) **más** #1465 (textos y monto de la isla) y #1466 (tarjeta índigo)
  fusionados solo en un árbol local (`f3c7cab98`): los dos siguen abiertos con auto-merge, frenados por el rojo de
  `gateway`. Se fusionan sin conflicto, así que se barrió lo que entrará cuando se destraben.
- **#1457 (cuotas con intereses) no entró**: está abierto por el mismo rojo. Las cuotas con intereses automáticos
  quedan sin barrer; la subida lo vuelve a medir.
- Versión publicada: **2.3.1** (App Store, `READY_FOR_DISTRIBUTION`). Build 1 de 2.4: `8c607ca325`.
- iPhone 14: TestFlight **2.4 (1)** y Yala Dev 2.3.1 (5).
- El job `gateway` cae en 1 de 63 casos de `gateway/test/applepay-pendiente.test.ts` desde #1463 y #1464 (corrida del
  push de `0ba37f412`). Es del servidor; por encargo no se midió ni se arregló.

## Despliegues de Dan (medidos hoy)

- `/config` de staging y producción: `manifestVersion 18`, `groupsManifestVersion 5`. **Lo pendiente de la build 1
  (presupuestos, cuotas, metas, ventas, grupos v5) ya está desplegado.**
- **Pendiente:** Apple Pay y banco sin doble aviso (#1460: migración `0009_applepay_pendiente` y la ruta
  `/mail/applepay-pendiente`) y la tarjeta por push (#1461: bandera `LIVEACTIVITY_PUSH` y su tarea de cada minuto).
  Medido: `POST /mail/applepay-pendiente` responde 404, igual que una ruta inexistente, en los dos servidores (inferido:
  no desplegado). Sin eso la app hace lo de antes; no frena la subida.

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias de lo nuevo | 37 suites (cuotas, préstamos, Live Activities, marcas ≈, Bandeja, fondo de campos, logo del banco, Apple Pay pendiente) sobre el árbol integrado | **354 casos en verde** |
| Pruebas de interfaz de lo nuevo | 9 clases: `LiveActivities24UITests`, `Cuotas24UITests`, `CuotasChipRegistroUITests`, `CuotasFilaDetalleUITests`, `CuotasYaIbaEnCuotasUITests`, `SaldoInicialEnCuotasUITests`, `PrestamoAsistenteUITests`, `PrestamoPantallaUITests`, `BancoLogoUITests` | **21 de 21 en verde** (12 min 49 s) |
| Live Activity, las cuatro tarjetas | Gancho `-uitest-live-demo` en la pantalla bloqueada: Apple Pay (completa, falta la cuenta, falta el monto, guardada, monto grande, con la app cerrada), pago planificado sin cuenta, presupuesto al 90 % y voz | Índigo con el logo en todas, en claro y oscuro, en el iPhone 17 Pro y el 16e. Textos nuevos («Aprobar en Yala», «Poner el monto en Yala», «Falta la cuenta») en es, en, pt-BR y ja sin cortes. 42.90, 954.00 y 12,480.00 caben enteros |
| Monto corto de la isla | `LiveActivities24IdentidadTextosTests`: 42.90, 954.50, 1,254.90, 12,480 y US$ | En verde. La isla no sale en las capturas del simulador: queda para el iPhone |
| Editar una venta con región de coma decimal (bloqueante de la build 1) | Prueba nueva `EditarVentaRegionComaUITests` en pt-BR: alta de 1.000,00, «Editar», guardar sin tocar | Verde: el campo sale «1000,00» y el detalle sigue en 1.000,00. **Con el editor viejo, la prueba cae** (mutante probado y revertido) |
| Cuotas | Pruebas de interfaz de arriba + formulario de compra en cuotas a mano | Bien. El formulario usa la tarjeta de Yala en Liquid Glass y Oscuro, y blanco en Claro |
| Préstamos del banco | `PrestamoAsistenteUITests` (3), `PrestamoPantallaUITests`, `BancoLogoUITests` (2) | Verde |
| Estadísticas, Flujo y Panel con «≈» | Semilla `realista` y `minimal` con cuenta en euros y en yenes | Saldo con «≈» en Panel, Registros y Estadísticas, con la misma cifra (S/ 107,567.95 en la semilla sola). La tarjeta «Saldo» del Panel no lleva «≈» → H2. Las marcas nuevas por categoría y por día no se pudieron provocar en el simulador (sus filas en divisa no llegan al 5 % o no sacan tasa dudosa); las fijan `MarcasAproximadasL19Tests` (13 casos) |
| Regresión corta | Panel, Registros, Estadísticas, Bandeja, Presupuestos y Planificados por enlace directo | Abren con sus datos y cuadran entre sí |
| iPhone chico | iPhone 16e: Live Activity y Planificación | Tarjetas bien. En Planificación, el chip «Cuotas» elegido queda a medias fuera de pantalla: es la card YAL-133 (backlog desde la build 1), sin cambios |

### iPhone 14 · TestFlight 2.4 (1), cuenta real, solo lectura

Yala 2.4 (1) abre con la cuenta real y carga el Panel. Solo se cerraron la hoja «Qué probar» de TestFlight y dos avisos
de la Bandeja con «Más tarde»; antes, una alerta del sistema de iMessage con «Cancelar». **Datos de prueba creados en la
cuenta real: ninguno.** No hay widgets de Yala en la pantalla de inicio. Lo nuevo desde la build 1 no está en esa build:
va en el humo posterior a la subida (`tanda.md`).

**Incidente (19:40):** para ver la isla se compiló una build de desarrollo y, por forzar la configuración `Debug`
(la de producción) en vez de `Debug-Dev`, la instalación **reemplazó la Yala de TestFlight 2.4 (1) del iPhone 14** por
esa build, con el mismo identificador. No se abrió: los datos de la cuenta real siguen en el teléfono y en la nube, y
no corrió ninguna migración. Se avisó al bot en el momento. **Pendiente de Jürgen: reinstalar Yala 2.4 (1) desde la app TestFlight del iPhone 14 sin abrir antes la build de desarrollo** (la restauración la decide él: reinstalar en la cuenta real choca con una regla dura). Con la opción A autorizada (19:42), se abrió TestFlight y se tocó «Instalar» en Yala 2.4 (1); TestFlight pidió confirmar «¿Quieres sustituir la versión actual…? Podrías perder los datos de la app» y, por instrucción, se canceló sin insistir. Yala no se abrió en ningún momento. Con el aviso aceptado por Jürgen (19:55), se volvió a tocar «Instalar» y se confirmó la sustitución. **Restaurado:** TestFlight terminó la descarga y ofrece «Abrir»; `devicectl` lista `com.jurgenschmidt.yala` 2.4 (1) en una instalación nueva (la ruta del paquete cambió respecto a la de la build de desarrollo). Yala no se abrió en ningún momento, así que no se sabe si conservó los datos locales del teléfono; lo de la nube no se tocó. La isla no se llegó a ver en el
teléfono: queda en el humo posterior a la subida (`tanda.md`, punto 1, paso 3).

### Dos dispositivos

No se pudo montar: Compartido, préstamos entre dos personas y la Nube con cuotas editadas necesitan dos sesiones de
`test@yala-app.pe`, y la sesión no tiene su contraseña (por encargo, no se pidió). El guion para Jürgen está en
`tanda.md`, punto 2. Los servidores ya tienen lo que esos flujos necesitan (manifiesto 18 y grupos 5).

## Hallazgos

| # | Qué | Gravedad | Frena la subida | Desde | Card |
|---|---|---|---|---|---|
| H1 | El job `gateway` del CI está rojo y deja fuera de 2.4 la identidad de la Live Activity y las cuotas con intereses | alta (proceso) | **no por sí solo**; sin resolverlo la build 2 sale sin la identidad | #1463/#1464 (servidor) | [YAL-427](https://linear.app/yala-pe/issue/YAL-427/ci-de-24-el-job-gateway-esta-rojo-y-frena-la-identidad-de-la-live) |
| H2 | Panel › Tendencias: la tarjeta «Saldo» no lleva «≈» aunque el saldo de arriba sí | baja | no | 2.3.1 (el fichero no cambió) | [YAL-426](https://linear.app/yala-pe/issue/YAL-426/panel-tendencias-la-tarjeta-saldo-no-lleva-aunque-el-saldo-de-arriba) |

Detalle en `tickets/backlog/2026-12-13-barrido-qa-2-4-build-2-hallazgos.md`. Capturas en `capturas/`.

## Para la subida (no son hallazgos)

1. **El rojo de `gateway` (YAL-427)**: con él, #1465 y #1466 no entran y la build 2 sale sin la identidad de la Live
   Activity. Medirlo antes de archivar.
2. **iPhone 14**: ya tiene otra vez la 2.4 (1) de TestFlight (incidente de arriba, restaurado). Al abrirla la primera
   vez, mirar que la cuenta real cargue sus datos.
3. #1457 (cuotas con intereses) tampoco ha entrado: lo que lleve la build 2 de cuotas es sin el interés automático.

## Hallazgos de la build 1 que decían «arreglado»

- **Precio y TEA ×100 al editar** (parte B, H1 y H2): arreglado (#1441). Medido en pantalla con la prueba nueva en
  pt-BR y fijado con su mutante. La TEA la fijan `MontoEditableLocalTests` (región por región) y la prueba de cableado
  que exige `MontoEditableLocal` en los cuatro editores de cuotas. Los editores nuevos desde la build 1 (saldo inicial
  en cuotas, préstamo) rellenan sus campos con el formato de la región, así que no repiten el fallo.
- **Cuatro chips de Planificación** (parte A, H1): sigue igual, en backlog (YAL-133). No es de esta build.
- **Curva proyectada con la venta como ingreso fijo** (parte B, H3): sigue en backlog (YAL-132).

## Arreglos en el PR

Ninguno en la app. El PR añade la prueba `YalaUITests/BarridoQA24/Build2/EditarVentaRegionComaUITests.swift`, este
informe, la tanda y los dos tickets.

## Cards

- Pasaron a done: YAL-391 (corte de cuotas) y YAL-405 (tarjeta con cuenta y categoría).
- Siguen en QA: YAL-420 y YAL-421 (esperan su merge e isla), YAL-406 y YAL-408 (esperan a Dan), YAL-43 (decisión) y
  YAL-37 (web). Detalle en `tanda.md`.
- Nuevas: YAL-426 y YAL-427. Comentario con dato nuevo en YAL-425 (la prueba de «Guardar» de la tarjeta pasó en el
  árbol integrado).

## Tiempo de pruebas de interfaz

~21 min de XCUITest (21 casos de lo nuevo, más 5 corridas de la prueba nueva: una sin arranque por el simulador
bloqueado tras las capturas, dos para ajustar el formato y la del mutante). El recorrido a mano con capturas no usa
XCUITest. La suite completa no se corrió en local: la cubre el CI del PR.
