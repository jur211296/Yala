# Reproducir y arreglar las pruebas de interfaz en rojo de 2.3 (nueve tandas) o ponerlas en cuarentena con dueño
---
toca: YalaUITests/ArreglosUIEnRojo23/,YalaUITests/FlujoDeCajaFluidez/,YalaUITests/HojaCuentaTarjeta/,YalaUITests/CalendarioPagosOpcionA/,YalaUITests/FlujoCambiarLimite/,YalaUITests/TextosGrandesTendenciasYAproximados/,tickets/backlog/2026-12-01-ui-en-rojo-nueve-tandas-2-3.md,tickets/done/2026-12-01-ui-en-rojo-nueve-tandas-2-3.md
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (1-dic, 9:26): «métela de una vez». Base `2.3` (la rama 2.4 aún no existe).

## Contexto
La corrida de CI de 2.3 de anoche (commit 72980ff, [log](https://github.com/jur211296/Yala/actions/runs/46564852521)) salió en verde porque la interfaz no frena el CI, pero las tandas de UI 3, 4, 5, 6, 7, 9, 10, 13 y 14 tuvieron pruebas en rojo: estado de cuenta de tarjeta en flujo de caja, tendencias con una semana, calendario de pagos, abrir cuenta desde Siri, la hoja «Otros» de Necesarias, archivar una cuenta y su historial, textos grandes en inglés y cambiar el límite solo de este mes. Además un test de monto fijo en USD se colgó y no se reintentó. Card: «Nueve tandas de pruebas de interfaz en rojo en 2.3: arreglarlas o dejarlas en cuarentena con dueño». Las dos pruebas «Nuevo registro desde Compartido» y «Añadir persona» son de otra sesión: no las toques.

## Qué se pide
1. Saca del log la lista exacta de pruebas en rojo por tanda y busca qué carpetas de `YalaUITests/` las contienen. Si alguna vive fuera de las carpetas de `toca:`, edita solo ese archivo puntual y anótalo en el cierre.
2. Reprodúcelas en el simulador, en tanda y solas, tres corridas cada una. Separa tres casos: la app está mal (arréglala con su test), la prueba está mal o depende del orden (arréglala), o es inestable sin causa clara (cuarentena con dueño y motivo, siguiendo el mecanismo de cuarentena que dejó la sesión de verificación del 17-nov).
3. El test de monto fijo en USD que se colgó: averigua por qué no se reintentó y arréglalo o déjalo en cuarentena.
4. Meta: la corrida siguiente de 2.3 trae sus tandas de UI sin rojo sin explicar. Cada prueba queda arreglada o en cuarentena con dueño y motivo.
5. Pasa a done la card con evidencia. Enlaza o crea la card de todo ticket nuevo.
6. Pruébate solo al máximo con simulador, tests y capturas, criterio de /barrido-qa. Si una carga es mejor en el celular, usa el iPhone 14 de DeviceMCP. En la Mini un solo simulador; en la Max hasta dos, o el iPhone 14.
7. Informe de cierre como artifact visual de Claude: una tabla compacta (prueba, causa, qué se hizo, evidencia), poco texto por celda.

## Qué NO hay que tocar
- Nada fuera de `toca:` salvo lo del punto 1. No cambies workflows de GitHub ni el runner. No toques los `.ckdb`. Sin firma de IA en commits ni PR.

## Cómo se sabe que está bien
- Las pruebas pasan en tanda en el simulador, o están en cuarentena con dueño. PR contra `2.3` en auto-merge; espera como máximo ~5 min.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar». Español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones (resueltas en semiautónomo; solo la 7 pasó por el bot)

1. **Qué cuenta como «rojo»:** el rojo final tras los reintentos que nombra el veredicto de cada tanda (`→ detalle=rojos: …`), no los fallos que se rescataron. Diez casos en nueve tandas, más la tanda 6, que agotó su tope sin `.xcresult`.
2. **La tanda 6 entra** con sus dos rojos que se repetían (detalle de línea, Grupos). Grupos se deja: el encargo dice que las pruebas de Grupos «Nuevo registro desde Compartido» y «Añadir persona» son de otra sesión.
3. **Ficheros fuera de `toca:`** que se editan, un fichero por prueba (punto 1 del encargo): `Flows/CreditCardStatementUITests.swift`, `Finde23ProductoDecidido/…`, `Flows/SiriIntentsUITests.swift`, `Flows/FlujoNecesariasLote08UITests.swift`, `Flows/ArchivedAccountKeepsHistoryUITests.swift`, `FlujoDetalleLinea/…`, y `qa/cuarentena.json` (lo pide el mecanismo de cuarentena).
4. **Prueba que se reproduce y es de fecha:** se arregla la prueba, no la app (la app hace lo correcto el día 1).
5. **Prueba que no se reproduce en local:** arreglo razonado y además cuarentena con dueño frank y fecha de salida, como el precedente del 25-nov. Así la próxima nocturna sale sin rojo sin explicar y el aviso dice si el arreglo funcionó.
6. **Cuelgue en USD:** no se toca `ci-ui-veredicto.py` (no reintentar cuelgues con otros rojos en la tanda es su regla). Arreglado el calendario, el próximo cuelgue se reintenta solo. Sin cuarentena.
7. **Tope de 30 min de interfaz:** se pasa ~8 min por la tercera vuelta corta. Lo aprobó el bot (opción A).
8. **Sin cambios en la app, workflows ni runner.** Mismo PR para arreglos y cuarentena, como el 25-nov.
