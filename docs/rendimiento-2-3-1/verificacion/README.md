# Verificar los tirones de 2.3.1 en TestFlight, con la cuenta real (5-dic-2026, noche)

Pedido de Jürgen (5-dic, 07:48 Lima): medir toda la app en el iPhone 14 con la build de TestFlight y la cuenta real en la
nube, antes y después de los arreglos de los tirones, para saber si de verdad mejoró.

## En qué quedó

- **El «antes» está medido**: TestFlight 2.3.1 (1), cuenta real de Jürgen, toda la ruta y 5 min de reposo (tabla abajo).
- **La build 2 no se subió.** Producción de iCloud no tiene `CD_InboxDraft.CD_chosenGroupID` (lo escribe el lote D,
  «Dejar para después» guarda el grupo) y el preflight frena la subida. Medido con `cktool export-schema`: los esquemas
  de Producción de `iCloud.com.jurgenschmidt.yala` y `.groups` son iguales a los del repo y no tienen el campo;
  Desarrollo sí. Una build que lo escribe ve rechazados esos registros sin aviso. Desplegar es de Dan con el OK de
  Jürgen; la sesión dejó checkpoint y card «Espera decisión».
- **Sin build 2 no hay «después»**, así que esta noche no hay veredicto. La continuación sube la build, mide con los
  mismos guiones y completa la tabla.

## El «antes»: TestFlight 2.3.1 (1), cuenta real, 5-dic 21:38 Lima

| Pantalla y gesto | Antes (2.3.1 build 1) | Después (build 2) |
|---|---|---|
| Panel, desplazar | 39 cps (mín. 19) · 3 cong. > 100 ms · peor 319 ms | — |
| Registros, entrar | entra 1070 ms · 2 cong. > 100 ms · peor 696 ms | — |
| Registros, «Todo el tiempo» | entra 3088 ms · 5 cong. > 100 ms · peor 721 ms | — |
| Registros, «Este mes» | entra 2078 ms · 1 cong. > 100 ms · peor 130 ms | — |
| Registros, desplazar | 58 cps (mín. 26) · 0 cong. > 100 ms · peor 44 ms | — |
| Estadísticas, Resumen | entra 2974 ms · 2 cong. > 100 ms · peor 1155 ms | — |
| Estadísticas, Resumen, desplazar | 58 cps (mín. 21) · 0 cong. > 100 ms · peor 35 ms | — |
| Estadísticas, Tendencias | entra 619 ms · 1 cong. > 100 ms · peor 413 ms | — |
| Estadísticas, Distribución | entra 536 ms · 1 cong. > 100 ms · peor 252 ms | — |
| Flujo de caja, entrar | entra 3201 ms · 4 cong. > 100 ms · peor 2307 ms | — |
| Flujo de caja, desplazar | 58 cps (mín. 56) · 0 cong. > 100 ms | — |
| Comparativa, entrar | entra 345 ms · 1 cong. > 100 ms · peor 260 ms | — |
| Comparativa, desplazar | 32.5 cps (mín. 17) · 0 cong. > 100 ms | — |
| Presupuestos, entrar | entra 3325 ms · 3 cong. > 100 ms · peor 1746 ms | — |
| Pagos planificados, entrar | entra 943 ms · 1 cong. > 100 ms · peor 761 ms | — |
| Pagos planificados, desplazar | 58 cps (mín. 58) · 0 cong. > 100 ms · peor 35 ms | — |
| Compartido, entrar | entra 1460 ms · 1 cong. > 100 ms · peor 401 ms | — |
| Compartido, desplazar | 39.5 cps (mín. 16) · 0 cong. > 100 ms · peor 48 ms | — |
| Bandeja, abrir | entra 521 ms · 1 cong. > 100 ms · peor 429 ms | — |
| Bandeja, desplazar | 53.5 cps (mín. 23) · 0 cong. > 100 ms | — |
| Ajustes, abrir | entra 473 ms · 1 cong. > 100 ms · peor 386 ms | — |
| Ajustes, desplazar | 57.5 cps (mín. 52) · 0 cong. > 100 ms | — |
| Volver del segundo plano | entra 3088 ms · 2 cong. > 100 ms · peor 679 ms | — |
| Cambiar Panel ↔ Registros | 6 cambios · 6 cong. > 100 ms · peor 255 ms · entrada máx. 1728 ms | — |
| Reposo 5 min en el Panel | min 1: CPU 5.8 %, Fair · min 2: CPU 1.5 %, Fair · min 3: CPU 2.3 %, Fair/Nominal · min 5: CPU 1.3 %, Nominal | — |

Lo que más pesa en la build 1, de peor a menos malo:

- **Entrar en Flujo de caja**: un congelamiento de 2,3 s (2,3-2,5 s en las tres pasadas) y la pantalla no responde hasta
  los 3,2 s.
- **Entrar en Presupuestos**: 1,7 s de congelamiento; responde a los 3,3 s.
- **Estadísticas, Resumen**: 0,7-1,6 s de congelamiento según la pasada; responde a los ~3 s.
- **Registros**: entrar congela ~0,7 s; «Todo el tiempo» encadena 5 congelamientos (peor 0,7-0,9 s) durante 3 s.
- **Volver del segundo plano**: 2 congelamientos (peor 0,7 s) en los 3 s siguientes. Cada cambio Panel ↔ Registros
  congela ~0,23 s.
- **Desplazar** va a 58 cps donde no hay vidrio en el contenido (Registros, Estadísticas, Flujo de caja, Pagos,
  Ajustes) y a 32-40 cps en el Panel, Compartido y Comparativa.
- **Calor**: tras ~18 min de ruta, el estado térmico queda en «Fair» (un escalón sobre normal) y vuelve a «Nominal» al
  tercer minuto de reposo. Con el teléfono en carga, que también calienta. En reposo Yala gasta 5,8 % de CPU el primer
  minuto y ~1,5 % después, con ~120 despertares por segundo. (El minuto 4 se perdió: la traza se colgó al guardar.)

**Variación entre pasadas** (mismo guion, 20:44, 21:15 y 21:38): desplazar el Panel 34,5 / 38 / 39 cps; peor
congelamiento al entrar en Registros 682 / 631 / 696 ms; «Todo el tiempo» 782 / 895 / 721 ms; Estadísticas, Resumen
1.643 / 678 / 1.155 ms; Flujo de caja 2.297 / 2.514 / 2.307 ms. En el resto la variación ronda el 10-15 %; en
Estadísticas, Resumen, pasa del doble, así que ahí solo cuenta un cambio grande.


## Cómo se midió

- **iPhone 14** (iOS 27.2.1, por cable y en carga), **TestFlight 2.3.1 (1)** con la cuenta real (3.078 registros en el
  diagnóstico de la mañana). Solo se miró: ningún dato creado, editado ni borrado. Los avisos de arranque se cerraron
  con «Más tarde» y la ayuda de Estadísticas con «Cerrar» (estado de la interfaz, no datos); el período de Registros
  quedó en «Este mes», como estaba.
- **Instruments en «todos los procesos»**, que sí funciona contra una build de TestFlight: Animation Hitches por tramo
  (cuadros por segundo, congelamientos del hilo principal) y Activity Monitor + Thermal State en el reposo (CPU,
  despertares y estado térmico).
- **Ruta fija por coordenadas, con marcas de hora** (`scripts/ruta.py`): sin buscar por texto, que pide el árbol de
  accesibilidad y mete trabajo en el hilo principal de la app. Trece tramos de menos de 30 s, en orden, desde Yala
  recién abierta en frío, y después 5 min en el Panel sin tocar.
- **Definiciones** (`scripts/analizar.py`): congelamiento = el hilo principal de Yala no atiende más de 100 ms (hang
  potencial de Instruments, uniendo los contiguos); también se cuentan los de más de 50 ms para comparar con el
  diagnóstico. Entrada = del toque al final del último congelamiento de más de 50 ms que empieza en los 3 s siguientes y antes del toque
  siguiente (0 = ninguno).
  cps = cuadros mostrados por segundo en la pantalla, mediana y mínimo de los segundos enteros del tramo (el iPhone 14
  es de 60 Hz). Estado térmico: el del sistema, con el teléfono en carga.
- **Tres pasadas «antes»; vale la tercera** (21:38). En las dos primeras, el último desplazamiento hacia arriba de la
  Bandeja y de Ajustes llegó al tope de la hoja, la arrastró y la cerró; el toque de «Cerrar» cayó entonces en el botón
  del Panel y la volvió a abrir (visto en el vídeo). La Bandeja quedó en modo «Seleccionar» con 0 elegidos y después
  se cerró: ningún dato tocado. En las hojas la ruta ahora solo desliza hacia abajo y cierra con su botón, y espera
  1,5 s tras cada desplazamiento antes de tocar (un toque con la lista aún en movimiento solo la frena). Los diez
  primeros tramos de las pasadas 1 y 2 sirven como muestra de la variación entre pasadas.
- **Reposo en trozos de 60 s**: una sola traza de 5 min con Activity Monitor se colgó al guardar y no se pudo leer.
- **Grabación de pantalla** de toda la pasada (Device MCP), como evidencia. Los vídeos y las trazas (~470 MB por tramo)
  no van al repo; las rutas, en el cierre del PR.

### Por qué tramos cortos

Con «todos los procesos», una traza de 70 s con tres instrumentos guardó solo los primeros ~28 s, y una de 120 s se colgó
al guardar y dejó Instruments trabado en el teléfono (las trazas siguientes salían vacías). Lo destrabó matar el
`DTServiceHub` del iPhone con `devicectl device process signal`. Con Animation Hitches solo y menos de 30 s, cada traza
sale entera.

## Cómo continuar (build 2 y «después»)

1. Comprobar que Producción ya tiene el campo: `xcrun cktool export-schema --team-id 3WKFFVD66J --container-id
   iCloud.com.jurgenschmidt.yala --environment production --output-file <tmp>` y buscar `CD_chosenGroupID`. Si está,
   re-exportar `Cloudkit Schemas/yala-production.ckdb` y retirar la entrada de `pendingProductionDeploy`.
2. Subir 2.3.1 (2) con la receta de la build 1 (`CURRENT_PROJECT_VERSION = 2` en los 24 bloques; `asc builds
   next-build-number --version 2.3.1` da 2 el 5-dic) y estas notas: `docs/qa/testflight-2-3-1-build-2/`.
3. Actualizar Yala en el iPhone 14 **desde TestFlight** (sin borrar ni reinstalar), dejar que sincronice, comprobar con
   `device-mcp-cli elements` que las coordenadas de `ruta.py` siguen valiendo, y repetir la pasada igual que el «antes»:
   Yala cerrada y abierta en frío, ~15 s, y `scripts/medir.sh despues todo <carpeta>`.
4. `scripts/analizar_fase.sh <carpeta> despues` y `scripts/comparar.py <carpeta-antes> <carpeta-despues>`; los JSON del
   «antes» están en `antes/` de esta carpeta.
