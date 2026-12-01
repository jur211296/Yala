Yala
# Subir Yala 2.3 (14) a TestFlight con todo lo mergeado esta noche y las notas de prueba para Jürgen
---
toca: Yala.xcodeproj/project.pbxproj,Cloudkit Schemas/,docs/qa/testflight-2-3-14/,docs/guias/novedades-2-3/,tickets/backlog/2026-11-30-testflight-2-3-build-14.md,tickets/done/2026-11-30-testflight-2-3-build-14.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/barrido-qa-profundo-2-3-antes-build-14
---

Pedido de Jürgen (30-nov, noche): subir la build 14 para probarla mañana temprano, antes de producción. Última sesión de la noche.

## Contexto
- En TestFlight está la 2.3 (13). Receta: igual que la build 13 (`docs/qa/testflight-2-3-13/` y su ticket), incluida la extensión `YalaNotificacionSinDuplicar` firmada dentro de `PlugIns/`.
- Esto es un build de prueba para el grupo interno, no un envío a la tienda. Jürgen quiere tenerlo mañana a primera hora: no te quedes esperando indefinidamente.

## Qué se pide
1. `git fetch` y `gh pr list --base 2.3`. Si hay PR abiertos de 2.3 con el CI corriendo, espera con avance cada 3 min hasta 60 min. Si pasado ese tiempo alguno sigue abierto o en rojo, sube igual con lo que ya está mergeado y deja escrito en las notas de prueba y en el cierre qué PR faltó y qué cambio no lleva. Si el CI de 2.3 está en rojo por un fallo real de compilación, no subas: `BLOQUEANTE:` con la causa.
2. Si el barrido anterior dejó un `BLOQUEANTE:` en su cierre o ticket (`docs/qa/barrido-2-3-profundo-antes-build-14/`), léelo: si es un fallo grave que haría la build inútil para probar, no subas, deja checkpoint y card «Espera decisión» para Jürgen; si no, sube y menciónalo en las notas.
3. Número de build: el siguiente después del 13 (confirma en App Store Connect cuál es el último). La versión sigue en 2.3.
4. Antes de archivar, comprueba con `cktool` que los esquemas de Producción de iCloud tienen todos los campos del modelo de hoy. Si falta alguno, no lo des de alta tú: `BLOQUEANTE:` para Jürgen.
5. Archiva y sube con firma en la nube con la clave `.p8`, como la build 13. dSYM a Sentry y distribución al grupo interno, con el iPhone 14 como tester interno. No envíes a revisión de App Store. Confirma en el `.xcarchive` que la `.appex` está dentro de `PlugIns/` y firmada (`codesign -dv --verbose=4` y `codesign --verify --deep --strict`) y que App Store Connect procesó la build sin avisos. Si fallan credenciales o firma, no las inventes: `BLOQUEANTE:`.
   - Sentry no asoció los commits de la build 13 porque no encontró la release anterior (los dSYM sí subieron): mira por qué en el paso de release y, si es un ajuste mínimo del script de subida, hazlo; si no, déjalo en una card.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-14/`: qué cambió desde la 13 y qué probar primero (lo que quedó en «in qa» para Jürgen de los lotes de esta noche, con su guion corto). Pon al día la guía de novedades 2.3 conservando los ids. Pega las notas en TestFlight como «Qué probar».
7. Entrega: artifact visual de Claude con el número de build, qué incluye, qué no entró y qué probar primero. Enlázalo en «Qué salió».
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código de la app: los bugs van a cards. Nada de producción salvo la subida a TestFlight. No despliegues gateway, web ni conector. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- La build 14 aparece procesada en TestFlight para el grupo interno y el cierre trae su número.
- Un PR contra 2.3 en auto-merge. Espera como máximo ~5 min por si choca y cierra sin esperar el CI.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 (Frank, 01:50 Lima, nocturno)

- PR abiertos de 2.3 al arrancar: 1254 (verde, entró 01:45), 1250, 1252 y 1253 en rojo por dos pruebas que caen el día 1
  del mes en cualquier rama (no propios); 1254 las arregla. Decidido: `update-branch` en 1250 y 1252; 1253 choca solo en
  índices (lo destraba el vigía). Espera con avance hasta 60 min (~02:50); lo que no entre se dice en las notas.
- Barrido anterior: sin `BLOQUEANTE:`. Su tanda depende de 1250, 1252 y 1253.
- Build: 14 (`asc builds next-build-number`: última procesada 13). Versión 2.3. 24 bloques del pbxproj.
- iCloud Producción (`yala` y `yala_dev`, `cktool export-schema`): idéntico al repo y con todos los campos de
  desarrollo; `pendingProductionDeploy` vacío; ningún PR pendiente toca modelos SwiftData.
- Sentry: la build 13 falló en `set-commits` («Could not find the SHA of the previous release»). Ajuste mínimo:
  `--ignore-missing` en `scripts/sentry-subir-dsym.sh` (autorizado por el punto 5).
- Pase de estrés: no aplica (subida sin cambio de interfaz propio). Pruebas de interfaz: no corre ninguna.
- Gate: el diff toca pbxproj y un script → gate de build; el contenido de la app ya pasó su CI en cada PR.
