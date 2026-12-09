---
name: mutante-con-productos-mixtos
description: Probar que un XCUITest nuevo cae con la app de antes sin recompilar la base — productos mixtos (runner nuevo + Yala.app vieja) y test-without-building.
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Mutante con productos mixtos"
---

Para saber si un caso de regresión nuevo cae con el código de antes, sin otro build de la base: copia los productos del
«después» a otra carpeta sin la app (`rsync -a --exclude 'Yala.app'`), pon dentro la `Yala.app` del «antes»
(`rsync -a --delete …/Yala.app/ …`; la app se llama `Yala.app`, no `Yala Dev.app`) y corre
`xcodebuild test-without-building -xctestrun <mixto>/…xctestrun -only-testing:…`. El runner trae el test nuevo y
conduce la app vieja. Sirve también para sacar con el test nuevo una captura del «antes» que el test viejo no lograba.

**Why:** el 29-nov (lote de textos grandes) costó 1 min en vez de los ~13 de compilar la base otra vez, y destapó que
uno de los cuatro casos (filtro de categorías) pasaba también con la app vieja en el SE.

**How to apply:** compila el «antes» al empezar, en su propio `-derivedDataPath`, antes de tocar nada; guárdalo hasta
el cierre. Un identificador nuevo hace caer el caso viejo por «no existe»: dilo así, no como «cae por el motivo».
Relacionado: [[antes-del-iphone-con-git-archive]].
