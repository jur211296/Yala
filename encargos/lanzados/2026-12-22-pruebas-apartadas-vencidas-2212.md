Yala
# Resolver las siete pruebas apartadas que pasaron su plazo de 14 días

---
cierre: cierra-sola
esfuerzo: high
release: no
card: YAL-700
escrito: 2026-12-22
pruebas-ui: si
pruebas-pesadas: si
toca: qa/cuarentena.json, YalaUITests/Flows/PersonalToGroupConversionUITests.swift, YalaUITests/Flows/CreditCardStatementUITests.swift, YalaUITests/FlujoCambiarLimite/FlujoCambiarLimiteUITests.swift, YalaUITests/Flows/ArchivedAccountKeepsHistoryUITests.swift, YalaUITests/Flows/SiriIntentsUITests.swift, YalaUITests/TextosGrandesTendenciasYAproximados/TextosGrandesRegresionUITests.swift, tickets/done/pruebas-apartadas-vencidas-2212.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolar el orden del repo ese día («Orden del repo: que recomiendas? encola»). Este punto va en su propia sesión porque pide correr pruebas de interfaz y decidir prueba por prueba.

## Contexto

`qa/cuarentena.json` lista pruebas que el CI puede rescatar al repetirlas. Su regla: a los 14 días en la lista sin arreglo, la prueba se arregla y sale, o se borra con su porqué. Las siete que hay entraron el 25-nov (dos) y el 1-dic (cinco), con salida prevista el 9-dic y el 15-dic, y siguen ahí el 22-dic. Son pruebas de interfaz de la nocturna: dos de pasar un gasto personal a un grupo, el pago de la tarjeta en el flujo de caja, cambiar el límite solo de este mes, archivar una cuenta, abrir una cuenta desde Siri y el aviso de ejemplo en inglés con textos grandes. Cada una trae su motivo y su ticket.

El PR #1652 («Pruebas: «Volver a Pro», la tarjeta de un pago y «Cómo usas Yala» dejan de fallar a ratos») agrega una octava entrada, del 22-dic, que todavía está en plazo. No la toques.

## Qué se pide

Para cada una de las siete:
1. Mira los resultados de las nocturnas recientes si están disponibles y corre la prueba en local varias veces.
2. Si ya pasa estable, sácala de la lista.
3. Si sigue fallando, arréglala si el arreglo es de la prueba o pequeño; si el arreglo es grande o es un fallo de la app, deja la prueba fuera de la lista solo si corresponde según la regla, y deja ticket con lo que falta.
4. Si la prueba ya no prueba nada útil, bórrala con su porqué.

Deja la lista solo con pruebas dentro de plazo.

## Qué NO hay que tocar

- La octava entrada del PR #1652.
- El modo observar/bloquear de la lista y el workflow del CI, salvo que sea imprescindible.
- El comportamiento de la app, salvo un fallo pequeño que cause el rojo de una de estas pruebas.

## Cómo se sabe que está bien

Ninguna prueba de `qa/cuarentena.json` pasa de 14 días, salvo la del 22-dic si ya entró. Cada una de las siete queda explicada: salió, se arregló o se borró, con evidencia. Las pruebas tocadas pasan varias veces seguidas. PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1). Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge del PR #1652: rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **Con qué se juzga cada prueba:** las nocturnas del 5 al 17-dic (12 con datos) más vueltas en local. Desde el 18-dic la nocturna no corre la interfaz.
- **La del pago de la tarjeta:** esperaba una nocturna de los días 19 a 31. Hoy es 22 y el pago cae en el mes siguiente: la vuelta en local cubre ese caso.
- **Arreglar fuera del `toca:`** (asumido): la causa está en los datos de prueba (`Yala/Seed`), no en la prueba ni en la app. Nadie más toca esos ficheros y solo existen en desarrollo.
- **Alcance del arreglo** (asumido): las cuatro semillas con el mismo sorteo, porque el filtro solo recorta lo que ya podía salir.
- **La nocturna sin pruebas de interfaz:** ticket y card aparte. El workflow del CI está fuera de este encargo.
