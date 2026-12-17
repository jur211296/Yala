# Barrido QA de 2.4 antes de la build 5 (17-dic-2026)

**La subida puede seguir: sí**, porque los 15 PR de 2.4 están dentro, el único hallazgo grave quedó
arreglado en ese mismo código y no queda ningún PR abierto contra 2.4.

Sesión en la Max, desde las 00:40 de Lima. Card YAL-524. Artifact visual: https://claude.ai/artifact/QhrSVhpeKY8FNoKFj39P9X

## Qué código se barrió

- **Commit medido: `b94cd5335`** (`origin/2.4` con todo adentro). Su código de iOS es idéntico, byte a byte, al del árbol que pasó
  las pruebas en la Max (`fdb10e4bd`): lo que se sumó después es solo la web.
- Publicada: **2.3.1** (App Store). Última de TestFlight: **2.4 (4)**.
- iPhone 14 de pruebas, leído sin tocar nada: Yala 2.4 (4) y Yala Dev 2.4 (2). No trae nada de lo nuevo.

## Los PR de 2.4

Al arrancar había 15 PR abiertos. Ninguno tenía un rojo propio: caían por la prueba de tiempo del lote L30 (la arregló
#1520), por el texto «Debés» de la web (#1517) o porque la máquina de GitHub agotó sus 40 minutos. Se juntaron en un
solo PR, **#1534**, que los trae con sus commits tal cual. Al entrar, GitHub los marcó como mergeados.

| PR | Qué trae | Estado | Commit de merge |
|---|---|---|---|
| #1486 | Guardar un movimiento detectado como transferencia | mergeado | `e549b4eb7` |
| #1492 | Yala IA en el chat | mergeado | `047fa244a` |
| #1493 | Yala IA en vacíos, carga lenta, errores y Ajustes › Yala IA | mergeado | `2467d9913` |
| #1494 | Yala IA en presupuestos, estadísticas, hitos y Yala Pro | mergeado | `26f2e146f` |
| #1498 | El aviso abre la Bandeja con la fila resaltada; comercio sin prefijo de pasarela | mergeado | `a7bd964ca` |
| #1510 | «Volver a Pro» y comparación de ofertas | mergeado | `a7bd964ca` |
| #1511 | Buscar gastos dentro de un grupo | mergeado | `a7bd964ca` |
| #1513 | La vuelta a iCloud de una cuenta migrada pregunta por lo ajeno | mergeado | `8947a4bb2` |
| #1514 | CI: compilar las pruebas sin repetir trabajo | mergeado | `cb44ec125` |
| #1516 | Versión e inventario de la build 4 | mergeado | `6947c5827` |
| #1519 | El monto no pierde teclas; arreglos de iPad | mergeado | `aa3eb5346` |
| #1521 | Cerrar sesión avisa a tiempo con un historial largo | mergeado | `420a5928b` |
| #1524 | La cobertura se agrega en fragmentos | mergeado | `0c6ad8fae` |
| #1526 | Monto, parte 1: diez pantallas más | mergeado | `60496eca2` |
| #1532 | Monto, parte 2: las otras diez | mergeado | `f96d593e7` |
| **#1534** | La integración de los 15 y los arreglos del barrido | mergeado | `b94cd5335` |

De los que nombraba el encargo, #1496, #1501 y #1520 ya habían entrado antes de arrancar.

**Invitar a un grupo por correo (opción B) no está en 2.4.** El encargo lo daba por hecho con #1511, pero ese PR solo
trae la búsqueda de gastos: la opción B pide que el servidor mande correos y aún no se construye. Sigue en YAL-40.

## Para la subida

1. **iCloud y Supabase:** nada nuevo que desplegar. Los 15 PR no tocan ningún modelo ni migración.
2. **Gateway:** #1498 cambia `gateway/src/mail/read.ts` (el comercio sin prefijo de pasarela). No está desplegado. No
   frena: la app quita el prefijo al guardar.

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | Suite entera sobre el árbol final | **19.534 casos en 2.501 suites, en verde** |
| Interfaz | 37 casos en 9 clases en el iPhone 17 Pro; 5 en un iPad Pro 11 | En verde |
| Mascota en sus 11 lugares | Capturas en 17 Pro y SE, claro y oscuro, es, en, pt-BR y ja, y XXL | Bien tras H3 y H4 |
| Bandeja | Encabezado, chip «Avisos», vacía, aviso que resalta su fila | Bien tras H3 |
| Transferencia desde la Bandeja | S/ 42.50 de Cuenta Principal a Ahorros USD | Bien tras H2. Los dos saldos se mueven y el total no cambia (S/ 0.01 de redondeo) |
| Monto | `CursorDelMonto`, `SplitCalculator`, `AccountCardPickers`; ráfaga de teclas en el iPad | Bien |
| Volver a Pro | Nunca tuvo, estuvo y reembolsado | Bien |
| Buscar en un grupo | Por pagador, importe y descripción, y a mano | Bien |
| Vuelta a iCloud | `ReverseICloudPriorDataUITests` (13) y unitarias | Bien tras H1 |
| Cierre de sesión con historial largo | Unitarias | Bien |
| Importar, exportar y vaciar | Unitarias | Bien; sin cambios desde la build 4 |

### La mascota, lugar por lugar

| Lugar | Visto en |
|---|---|
| Bienvenida, Primeros pasos y primer registro | capturas 01 a 05 |
| Permiso de avisos y cabecera de tutoriales | build 4 y unitarias: sin cambios desde entonces |
| Grupos: empezar, invitar, saldos, cuentas claras | capturas 01 a 06 |
| Tarjetas en vivo | build 4 y unitarias: sin cambios desde entonces |
| Bandeja | capturas 01 a 05 y 09 |
| Íconos de ayuda en Panel, Planificación y formularios | capturas 01 a 06 |
| Chat y dictado | captura 06 |
| Vacíos, carga lenta, errores y Ajustes › Yala IA | capturas 01 a 05 y 09; Ajustes, por `MascotaVaciosCapturasUITests` |
| Presupuestos, estadísticas, hitos y Yala Pro | capturas 01 a 05 y 10 |
| Íconos de ayuda en Ajustes, Grupos y el resto | unitarias |

En la presentación de Grupos en portugués en el iPhone SE, y con XXL en español, la mascota se esconde: es la regla
decidida en la build 3 para que el título salga entero.

### iPhone 14 y dos dispositivos

- **iPhone 14:** solo se leyó qué versiones tiene. La build instalada no trae nada de esto. **Datos de prueba en la
  cuenta real: ninguno creado, ninguno borrado.**
- **Dos dispositivos:** no se montó, falta la contraseña de `test@yala-app.pe`. Guion en `tanda.md`.

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Estado |
|---|---|---|---|---|---|
| H1 | Tras cancelar una vuelta a iCloud, una pregunta vieja podía borrar de iCloud los registros de otro dispositivo | **grave** | frenaba | nuevo (#1513), nunca publicado | arreglado |
| H2 | En una transferencia de la Bandeja, la cápsula de moneda ponía la misma cuenta a los dos lados | media | no | nuevo (#1486) | arreglado |
| H3 | En el iPhone SE se cortaban frases y la barra tapaba el aviso de carga lenta | baja | no | nuevo (#1493, #1494) y build 4 (#1501) | arreglado |
| H4 | Con texto XXL, el vacío de Saldo del Panel se cortaba | baja | no | nuevo (#1493) | arreglado |
| H5 | Una transferencia a otra moneda no dice cuánto llega a la otra cuenta | baja | no | nuevo (#1486) | [YAL-552](https://linear.app/yala-pe/issue/YAL-552) |
| H6 | En el iPhone SE sin cuentas, «Crea tu primera cuenta» tapa la frase del vacío de Saldo hasta desplazar | baja | no | la frase es nueva (#1493); el botón, de antes | anotado |
| H7 | Dos pruebas fallan según la máquina: el sandbox de StoreKit y el cursor del monto fuera del hilo principal | de proceso | no | nuevo (#1510, #1519) | [YAL-553](https://linear.app/yala-pe/issue/YAL-553) |

Detalle en `tickets/backlog/2026-12-16-barrido-qa-2-4-build-5-hallazgos.md`. Capturas en `capturas/`.

## Tiempo e incidencias

- **Interfaz: 23 min** del tope de 30. El selector dejó fuera más de 400 clases por el techo: las corre la nocturna.
- **Una tanda del CI cayó por la máquina:** tardó más de 10 min en lanzar las pruebas y `xcodebuild` la dio por colgada
  («The test runner hung before establishing connection»), sin ningún caso en rojo. Se relanzó solo esa.
- **La nocturna del 16-dic corrió sobre la 2.4 de antes** de estos PR y ocupó cuatro de las cinco máquinas toda la noche.
  No se canceló.
- Una corrida local murió al lanzar la app en el simulador recién encendido y pasó al repetirla.
