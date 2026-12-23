---
name: el-signo-de-la-tarjeta-se-mide-aparte
description: Al comparar modelos que leen estados de cuenta, mide el signo por página de tarjeta y con varias repeticiones; un modelo barato o sin razonar invierte la página entera unas veces sí y otras no
metadata:
  type: feedback
  titulo: El signo de la tarjeta se mide aparte
  indice: medir-y-entregar
---

En el banco de páginas densas (2026-12-22), importes, fechas y filas salían casi perfectos en todos los modelos; lo que los
separó fue el signo de las tarjetas, invertido en la página entera y solo en parte de las lecturas.

**Why:** con una sola pasada, `gpt-6-luna` sin razonar parecía perfecto por texto; el fallo salió en la segunda. Una media
global («90 % bien») lo esconde: no son errores sueltos, es una página entera al revés.

**How to apply:** pinta el resultado página por página, no solo medias; repite tarjetas al menos 3 veces y, para las
finalistas, más. Y el comparador de comercios, sin tildes: el primero que escribí daba 45 % por eso.
