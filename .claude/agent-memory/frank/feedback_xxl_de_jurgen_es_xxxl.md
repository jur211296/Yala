---
name: xxl-de-jurgen-es-xxxl
description: Cuando Jürgen o una card dicen «letra XXL» o «el mayor tamaño que no es de accesibilidad», es el XXXL de iOS (UICTContentSizeCategoryXXXL, DynamicTypeSize.xxxLarge), no .xxLarge
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: «XXL» de Jürgen es el XXXL de iOS
---

«XXL» en una card o en boca de Jürgen es el tope del deslizador de Ajustes antes de los tamaños de accesibilidad:
el XXXL de iOS (`DynamicTypeSize.xxxLarge`, lanzamiento `-UIPreferredContentSizeCategoryName
UICTContentSizeCategoryXXXL`). Lo confirma la propia card («XXL, el mayor que no es de accesibilidad») y lo
reprodujo el 8-dic-2026 el plan de Flujo de caja en el iPhone SE: con XXXL cortaba «S/ 3,….62».

**Why:** el nombre corto de Jürgen no coincide con el enum de SwiftUI (`.xxLarge` existe y es un paso menos). Usar
`.xxLarge` como umbral arreglaría un tamaño que nadie reportó, o probaría con el que no falla.

**How to apply:** al leer «XXL» en un encargo, reproduce y fija el umbral en `.xxxLarge`; dilo en «Decidido sin
consultar». Para llegar a Reportes con XXXL en el SE, la tarjeta de Más no aparece: lanza con `-tabBarConfiguration`
que incluya `reports` y `selectTab(.reports)` (molde en `YalaUITests/ArreglosChicos24/`).
