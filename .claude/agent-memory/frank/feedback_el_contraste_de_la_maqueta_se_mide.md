---
name: el-contraste-de-la-maqueta-se-mide
description: Un color de maqueta con texto encima se mide con WCAG antes de construir; si choca con el criterio de contraste del encargo, gana el criterio y la desviación mínima va a «Decidido sin consultar»
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "El contraste de la maqueta se mide"
---

Antes de copiar un color de una maqueta con texto encima, calcula su contraste WCAG (un `python3` de diez líneas). Si no
llega al criterio del encargo, gana el criterio: elige el tono más cercano que pase y anótalo en «Decidido sin consultar».

**Why:** el 2026-12-13 (tarjeta índigo de la Live Activity, YAL-421) la maqueta B que eligió Jürgen arrancaba el
degradado en #7275F3 y el encargo pedía «texto blanco ≥ 4,5:1 en el punto más claro»: daba 3,78. El texto al 80 % y
las etiquetas en blanco al 20 % de la misma maqueta tampoco llegaban (3,56 y 3,27). Ni la maqueta ni el encargo lo
habían medido.

**How to apply:** mide fondo, texto secundario y rellenos translúcidos (mezcla el alfa sobre el fondo) en los dos modos
antes de escribir código; con la desviación, que la prueba de contraste lea los colores del fichero y su mutante sea
«devolver el color de la maqueta». Relacionado: [[alcance-minimo-salvo-incoherencia]].
