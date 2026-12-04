---
name: prefs-por-argumento-de-lanzamiento
description: Para simular un estado guardado en UserDefaults (destino pendiente tras reabrir, etc.) en el simulador, pásalo como argumento de lanzamiento; `simctl spawn defaults write` no llega al contenedor de la app
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Prefs por argumento de lanzamiento"
---

`xcrun simctl spawn <udid> defaults write com.jurgenschmidt.yala.dev clave valor` escribe en las preferencias del usuario
del simulador, no en `Library/Preferences` del contenedor de la app: la app no lo lee (1-dic-2026, simulando el arranque
tras «Vuelve a abrir Yala»; la app arrancó como si nada y tardé una vuelta en verlo).

Lo que funcionó: `xcrun simctl launch --console-pty <udid> com.jurgenschmidt.yala.dev -uitest -uitest-reset -clave valor`
(dominio de argumentos; un `Bool` como `YES`, una fecha como número). `--console-pty` saca los `print` de la app, que
`log show` no ve. Ojo: `removeObject` no quita una clave del dominio de argumentos, así que vale para UN arranque.

Y el `.app` instalado es el de la última corrida de XCUITest: si esa corrida era un mutante, estás probando el mutante.
Relacionado: [[prefs-del-simulador-y-navigationlink]].
