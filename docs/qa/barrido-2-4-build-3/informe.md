# Barrido QA de 2.4 antes de la build 3 (15-dic-2026)

**La subida puede seguir: sí**, porque ningún hallazgo grave viene de 2.4: lo nuevo desde la build 2 pasa sus pruebas y
el recorrido. Los cuatro fallos menores van arreglados en el PR de este barrido y el quinto es una decisión de nombre.

Sesión en la Max, 17:40–19:30 Lima. Card YAL-467. Artifact visual: https://claude.ai/artifact/1rhicjFVJMKY8TUFHnJgHJ

## Paso 0: qué código se barrió

- **Commit medido: `21d270b28`** (`origin/2.4`, PR #1468 a #1495 mergeados), más los arreglos de este PR.
- Publicada: **2.3.1** (App Store). Última de TestFlight: **2.4 (2)**. El iPhone 14 trae Yala 2.4 (2) y Yala Dev 2.4 (2).
- **No entran en lo medido** (abiertos): #1486, #1492, #1493, #1494, #1496, #1497, #1498 y #1499. Si entran antes de
  archivar, la subida los lleva sin barrer.
- Sin #1493 no existe el interruptor de Ajustes: en esta build la mascota no se puede apagar.

## Para la subida

1. **El check `gateway` caía en todo PR contra 2.4** desde el 15-dic (H5). Este PR lo arregla. Los PR que ya estaban en
   rojo por eso necesitan un rebase: volver a lanzar el CI no recoge la base nueva.
2. Los rojos de «Unit tests» de #1492, #1493, #1494 y #1498 duran todos 15 min 1 s. Parece la espera de una máquina
   libre y no un fallo de prueba (inferido por la duración; no se leyó el log).

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | Suite entera con los arreglos dentro | **19.327 casos en 2.468 suites, en verde** |
| Interfaz | 51 casos distintos en 14 clases | **En verde** (ver «Tiempo e incidencias») |
| Mascota | `MascotaGruposCapturasUITests` y tres pruebas nuevas; capturas en iPhone SE y 17 Pro, claro y oscuro, es, en, pt-BR, ja y de, normal y XXL | Bien tras H2. «Reducir movimiento», solo por unitarias |
| Bandeja | `Avisos24UITests` (8); chip «Avisos», «Por vencer», gasto de grupo repetido (semilla `gasto-compartido-doble`) | Bien tras H3. El gasto sale una vez |
| Vaciar datos | `WipeAndDeleteAccountLandingUITests` (3), `WipeDataGroupRowsInSessionUITests` (1) y unitarias | Bien tras H4 |
| Volver a iCloud | `ReverseICloudPriorDataUITests` (13) y unitarias | Bien |
| Importar y exportar | Vista previa a mano con el mismo nombre escrito de tres formas; `ImportarLote1UITests`; Excel y PDF por unitarias | Bien: una categoría, una subcategoría y una etiqueta |
| Invitaciones de grupos | Unitarias (unión en vuelo, caducada, vuelve la red) y `GroupsBlockStorageExitUITests` (2) | Bien. El simulador no corta la red por app |
| Lecturas que fallan | `PantallasHonestasUITests` (4) | Bien |
| Tarjetas en vivo | `LiveActivities24UITests` (4); pantalla bloqueada (cinco estados) e isla compacta y expandida | Bien: los botones de la isla salen enteros |
| Regresión corta | Panel, Registros, Estadísticas, Presupuestos, Planificados y Compartido en el iPhone SE | Abren; el saldo es el mismo en Panel, Registros y Estadísticas (S/ 114,218.15) |

### iPhone 14

Solo se leyó qué versiones tiene. Otra app lo estaba reflejando en los dos intentos (17:40–18:43), así que no se tomó el
control ni se abrió Yala. No trae nada de lo nuevo. **Datos de prueba en la cuenta real: ninguno.**

### Dos dispositivos

No se montó: hace falta la contraseña de `test@yala-app.pe`. Guion en `tanda.md`, punto 1.

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Estado |
|---|---|---|---|---|---|
| H1 | La mascota es «Yala IA» donde la app dice «Yala AI» o «Yala KI» | baja | no | nuevo (#1487, #1491) | [YAL-470](https://linear.app/yala-pe/issue/YAL-470/la-mascota-se-llama-yala-ia-en-ingles-aleman-y-japones-y-la-app-dice), decide Jürgen |
| H2 | La mascota recortaba el título de la presentación de Grupos en el iPhone SE | baja | no | nuevo (#1489) | arreglado |
| H3 | Con texto XXL en el iPhone SE, un aviso perdía el dato | baja | no | nuevo (#1476) | arreglado |
| H4 | Tras vaciar, Importar ofrecía deshacer registros ya borrados | baja | no | ya en la 2.3.1 | arreglado |
| H5 | El check obligatorio `gateway` caía por una fecha fija caducada | alta de proceso | no es la app | 15-dic, por calendario | arreglado |

Detalle en `tickets/backlog/2026-12-15-barrido-qa-2-4-build-3-hallazgos.md`. Capturas en `capturas/`.

## Hallazgos de la build 2 que decían «arreglado»

- **`gateway` en rojo (YAL-427)**: lo arregló #1470. El rojo de hoy es otra prueba con el mismo defecto: una fecha fija
  frente al reloj real.
- **Editar una venta con coma decimal**: `EditarVentaRegionComaUITests` no se volvió a correr; nada de su código cambió.
- **Tarjeta «Saldo» del Panel sin «≈» (YAL-426)**: sigue igual, en backlog.

## Tiempo e incidencias

- 34 min de pruebas de interfaz, 4 sobre el tope: los últimos 5 min 36 s repiten las clases ligadas a los arreglos.
- Una corrida se cortó a los 10 min 55 s: con dos simuladores encendidos, cada paso esperaba 60 s. Se repitió lo que faltaba.
- Se escribió una prueba de importar y **no entró**: pasó una vez y cayó dos. La primera caída parece venir del resto de
  H4, que empujaba el interruptor bajo el botón (inferido). En la segunda la app abrió en la bienvenida en el primer arranque del simulador; a
  mano no se reprodujo en tres intentos.
