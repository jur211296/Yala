---
name: yala-dev-en-iphone-es-debug-dev
description: Para instalar Yala Dev en el iPhone 14 se compila con la configuración Debug-Dev; con -configuration Debug sale com.jurgenschmidt.yala y pisa el TestFlight de la cuenta real
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: Yala Dev al iPhone: Debug-Dev, nunca Debug
---

Al compilar para el iPhone físico con `-scheme "Yala Dev"`, **no pasar `-configuration Debug`**: esa configuración es la
de la app de producción y da el identificador `com.jurgenschmidt.yala`. `devicectl device install app` la instala
encima del TestFlight de la cuenta real de Jürgen sin preguntar. La de Yala Dev es `Debug-Dev`
(`com.jurgenschmidt.yala.dev`), que es la que pone la scheme si no se fuerza nada.

**Why:** el 13-dic-2026 (barrido de la build 2) pasó exactamente eso: el TestFlight 2.4 (1) del iPhone 14 quedó
reemplazado por una build de desarrollo. No se abrió y no corrió ninguna migración, pero hubo que reinstalar desde
TestFlight; el encargo prohibía tocar el TestFlight.

**How to apply:** antes de `devicectl device install app`, leer `CFBundleIdentifier` del `.app`
(`PlistBuddy -c "Print CFBundleIdentifier"`) y parar si no termina en `.dev`. Relacionada: [[el-iphone-de-pruebas-es-el-14-por-cable]].
