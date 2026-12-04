Yala
# Subir Yala 2.3 (16) a TestFlight con lo mergeado desde la build 15 y las notas de prueba para Jürgen
---
toca: Yala.xcodeproj/project.pbxproj,Cloudkit Schemas/,docs/qa/testflight-2-3-16/,docs/guias/novedades-2-3/,tickets/backlog/2026-12-01-testflight-2-3-build-16.md,tickets/done/2026-12-01-testflight-2-3-build-16.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/barrido-final-qa-2-3-antes-build-16
---

Pedido de Jürgen (1-dic): esta es la última build antes de producción (no quiere una build 17). Nueva build de TestFlight después del barrido. Es un build de prueba para el grupo interno, no un envío a la tienda.

## Contexto
- En TestFlight está la 2.3 (15). Receta: igual que la build 15 (`docs/qa/testflight-2-3-15/` y su ticket), incluida la extensión `YalaNotificacionSinDuplicar` firmada dentro de `PlugIns/`.
- Regla de esta build: el barrido en el iPhone 14 va justo antes (`docs/qa/barrido-2-3-final-antes-build-16/`).

## Qué se pide
1. `git fetch` y `gh pr list --base 2.3`. Si hay PR abiertos de 2.3 con el CI corriendo, espera con avance cada 3 min hasta 60 min. Si pasado ese tiempo alguno sigue abierto o en rojo, sube igual con lo mergeado y deja escrito en las notas y en el cierre qué PR faltó y qué cambio no lleva. Si el CI de 2.3 está en rojo por un fallo real de compilación, no subas: `BLOQUEANTE:` con la causa.
2. Si el barrido anterior dejó un `BLOQUEANTE:` en su cierre o ticket, léelo: si es un fallo grave que haría la build inútil para probar, no subas, deja checkpoint y card «Espera decisión» para Jürgen; si no, sube y menciónalo en las notas.
3. Número de build: el siguiente después del 15 (confirma en App Store Connect cuál es el último). La versión sigue en 2.3.
4. Antes de archivar, comprueba con `cktool` que los esquemas de Producción de iCloud tienen todos los campos del modelo de hoy. Si falta alguno, no lo des de alta tú: `BLOQUEANTE:` para Jürgen.
5. Archiva y sube con firma en la nube con la clave `.p8`, como la build 15. dSYM a Sentry con la asociación de commits y distribución al grupo interno, con el iPhone 14 como tester interno. No envíes a revisión de App Store. Confirma en el `.xcarchive` que la `.appex` está dentro de `PlugIns/` y firmada (`codesign -dv --verbose=4` y `codesign --verify --deep --strict`) y que App Store Connect procesó la build sin avisos. Si fallan credenciales o firma, no las inventes: `BLOQUEANTE:`.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-16/`: qué cambió desde la 15 y qué probar primero (solo lo que el barrido dejó en «in qa» para Jürgen, con su guion corto; no le pongas lo que el barrido ya probó). Pon al día la guía de novedades 2.3 conservando los ids. Pega las notas en TestFlight como «Qué probar».
7. Entrega: artifact visual de Claude con el número de build, qué incluye, qué no entró y qué probar primero. Enlázalo en «Qué salió».
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código de la app: los bugs van a cards. Nada de producción salvo la subida a TestFlight. No despliegues gateway, web ni conector. Los archivos `.ckdb` sin commitear de Jürgen no se tocan. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- La build 16 aparece procesada en TestFlight para el grupo interno y el cierre trae su número.
- Un PR contra 2.3 en auto-merge. Espera como máximo ~5 min por si choca y cierra sin esperar el CI.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.
