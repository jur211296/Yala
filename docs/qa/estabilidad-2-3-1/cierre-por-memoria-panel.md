# El «cierre por memoria» del Panel en 2.3.1 (2): lo cerró la verificación, no iOS

Lote de estabilidad 2.3.1, punto 1 (6-dic-2026). Sentry YALA-IOS-B (WatchdogTermination) y YALA-IOS-1G (aviso de memoria
baja), iPhone 14 de QA, TestFlight 2.3.1 (2), durante la verificación de los tirones
(`docs/rendimiento-2-3-1/verificacion/`).

## Conclusión

**No es un fallo de Yala y no se cambia código.** Los siete WatchdogTermination de 2.3.1 son los cierres a la fuerza que
hizo la propia verificación para empezar cada pasada con Yala en frío. Sentry da por «el sistema la mató por memoria»
cualquier cierre en primer plano sin crash, y en TestFlight ese aviso está encendido a propósito
(`ErrorReportContextLogic.tracksHangsAndWatchdog`). El aviso de memoria baja sí fue real, pero lo provocó la carga de la
medición: con Instruments en «todos los procesos», la duplicación de pantalla y la grabación, al teléfono le quedaban
64 MB libres mientras Yala usaba ~170 MB de los ~3 GB que iOS le deja.

## Lo medido

| Dato | Fuente | Valor |
|---|---|---|
| Cierres a la fuerza de Yala (build 2) | transcripción de la sesión de verificación, `terminate_app` de Device MCP | 02:00:51 y 02:30:50 (Lima, 6-dic) |
| WatchdogTermination de la build 2 | Sentry YALA-IOS-B (leído por el bot con su conector) | 02:00 y 02:29:54 (última miga, el `groups/pull` de las 07:29:54 UTC) |
| Cierres a la fuerza de Yala (build 1) | transcripción, `device-mcp-cli apps terminate` y `devicectl … SIGKILL` | entre 20:23:28 y 21:38:25 (5-dic) |
| WatchdogTermination de la build 1 | Sentry | 5 eventos, de 20:23 a 21:38 (5-dic) |
| Migas antes del cierre | Sentry | Planificación → Panel → Compartido → Panel, segundo plano 07:18:51 UTC y vuelta a las 07:19:00, después quieta en el Panel |
| Tramos de la verificación | `despues/*.marcas.json` | planificación 02:13:57, compartido 02:15:37, segundo plano 02:18:50–02:19:10, reposo en el Panel 02:21:45–02:29:30 |
| Aviso de memoria baja | Sentry YALA-IOS-1G | 02:21:21: justo al arrancar la traza de Activity Monitor del primer reposo, tras guardar trece trazas de ~470 MB |
| Memoria de Yala | Sentry | app 170 MB (02:21), huella 184 MB y pico 204 MB (02:29); disponible para Yala: 2.887 MB |
| Memoria libre del teléfono | Sentry | 64 MB (02:21) |
| CPU de Yala en ese reposo | `despues/` (Activity Monitor) | 1,2–1,3 % cada minuto: el hilo principal no estaba bloqueado |
| Informes de iOS por memoria (JetsamEvent) | el propio iPhone 14 (Device MCP, `list_crashes`) | **ninguno el 6-dic**. Uno el 5-dic a las 20:52: mató solo a `AuthenticationServicesAgent` (límite propio); Yala seguía viva en primer plano con 135 MB, y los más grandes eran `backboardd` (511 MB) y `avconferenced` (251 MB), la pantalla y la duplicación |

Si iOS hubiera cerrado Yala por memoria, el teléfono tendría un JetsamEvent con Yala dentro a esa hora. No lo hay.

## Las dos hipótesis del bot, una por una

- **El sondeo de cada 60 s en el Panel** (sync, prefs y groups pull, más el Merkle): siguió sin cortarse de 02:21 a 02:29
  y Yala gastó 1,2–1,3 % de CPU en esos minutos. La huella pasó de 170 MB (`app_memory`) a 184 MB (`footprint`), pero son
  dos medidas distintas de Sentry y no prueban que crezca. No se hizo una medición larga de la huella en reposo: nada
  apunta a una fuga.
- **La vuelta del segundo plano**: el tramo de las 02:18:50 la midió entera (congelamientos de ~150 ms ya conocidos, en el
  encargo 06 de la verificación) y Yala siguió viva diez minutos más.

## Encontrado y no tocado

- Los cierres a la fuerza del QA sobre una build de TestFlight siguen contando como WatchdogTermination: ensucian
  YALA-IOS-B cada vez que se mide en el iPhone 14. El arreglo de noviembre solo los apagó en las builds de desarrollo.
  Ticket `2026-12-06-sentry-cuenta-cierres-forzados-del-qa-en-testflight`.
- Los 19 eventos anteriores (de 2.2 a 2.3, desde el 5-nov) no se cruzaron uno a uno. El de noviembre ya atribuyó 16 de
  17 a lo mismo (ticket `app-closed-by-ios-for-memory-yala-ios-b`, en `done`).
