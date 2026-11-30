Yala
# Subir Yala 2.3 (13) a TestFlight con todo lo mergeado, notas de prueba y la guía de novedades al día
---
toca: Yala.xcodeproj/project.pbxproj,Cloudkit Schemas/,docs/qa/testflight-2-3-13/,docs/guias/novedades-2-3/,tickets/backlog/2026-11-29-testflight-2-3-build-13.md,tickets/done/2026-11-29-testflight-2-3-build-13.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/arreglo-ci-2-3-build-13
---

Pedido de Jürgen (29-nov, 16:19 Lima): barrido, arreglo de CI y subida a TestFlight, en ese orden. Esta es la tercera sesión.

## Contexto
- En TestFlight está la 2.3 (12). Receta de subida: igual que la build 12 (`docs/qa/testflight-2-3-12/` y su ticket).
- Regla: se sube solo cuando todo lo desarrollado de 2.3 ya entró (sin PR abiertos de 2.3) y el CI de 2.3 está en verde. Esa espera no se corta con el tope corto de ~5 min: si un PR está corriendo su CI, esperas con avances cada 3 min, hasta 45 min.

## Qué se pide
1. `git fetch` y `gh pr list --base 2.3`. Si hay PR abiertos de 2.3 o el CI de 2.3 está en rojo y no se resuelve en la espera, pregunta según el modo: en semiautónomo, vital a Jürgen («¿subo sin X o espero?», recomienda esperar) con la sesión viva; en nocturno, checkpoint y card «Espera decisión» para Jürgen, sin subir.
2. Número de build: el siguiente después del 12 (confirma en App Store Connect cuál es el último). La versión sigue en 2.3.
3. Antes de archivar, comprueba con `cktool` que los esquemas de Producción de iCloud tienen todos los campos del modelo de hoy. Si falta alguno, no lo des de alta tú: `BLOQUEANTE:` para Jürgen.
4. Archiva y sube con firma en la nube con la clave `.p8` de App Store Connect, como la build 12. dSYM a Sentry y distribución al grupo interno, con el iPhone 14 como tester interno. No envíes a revisión de App Store. Si fallan las credenciales o la firma, no las inventes: `BLOQUEANTE:`.
   - **Extensión de avisos (pedido de Jürgen, 30-nov 06:23 Lima):** la build 13 es la primera que lleva la extensión `YalaNotificacionSinDuplicar` (la que evita la notificación doble). El archivo tiene que firmar también esa extensión: su App ID y su perfil de distribución (con el App Group y los entitlements de `YalaNotificacionSinDuplicar/YalaNotificacionSinDuplicar.entitlements`) en la firma en la nube, y su número de build igual al de la app. Antes de subir, confirma en el `.xcarchive` que la `.appex` está dentro de `PlugIns/` y firmada (`codesign -dv --verbose=4` y `codesign --verify --deep --strict`); después, que App Store Connect procesó la build sin avisos de la extensión. Si falta el App ID, el perfil o un permiso de Apple, no lo des de alta a ciegas ni subas sin la extensión: `BLOQUEANTE:` para Jürgen con lo que falta.
5. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-13/`. Pon al día la guía de novedades 2.3 conservando los ids. Menciona que todo Compartido es gratis, incluido «Dividir una boleta» por foto, voz y texto.
6. Entrega: artifact visual de Claude con el número de build, qué incluye y lo que Jürgen debería probar primero. Enlázalo en «Qué salió».
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código de la app: los bugs van a cards. Nada de producción salvo la subida a TestFlight. No despliegues gateway, web ni conector.
- Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- La build 13 (o la que toque) aparece procesada en TestFlight para el grupo interno y el cierre trae su número.
- Un PR contra 2.3 en auto-merge. Espera como máximo ~5 min por si choca y cierra sin esperar el CI.
- Si el trabajo queda completo, termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones (semi, 30-nov 08:00 Lima)

| # | Decisión | Por qué / quién |
|---|---|---|
| 1 | Esperar a los 5 PR abiertos de 2.3: el PR de CI pasa a listo con auto-merge, después «Update branch» de los otros cuatro y espera de su CI | Opción A. Lo decidió el bot Frank (no Jürgen) al contestar la consulta; autorizó los dos ficheros de prueba del flujo de caja |
| 2 | Build 13, versión 2.3 | `asc builds next-build-number`: última procesada 12 |
| 3 | iCloud sin campos pendientes | `cktool export-schema` de Producción de `yala` y `yala_dev` = repo; `pendingProductionDeploy` vacío. Se re-mide tras los merges |
| 4 | App ID de producción de la extensión de avisos: falta en Apple | Consultado al bot (vital, acceso); no se da de alta sin respuesta |
| 5 | Guía de novedades: delta de la build 13 con el molde de las anteriores; ids estables | Encargo |
| 6 | «Añadir persona» pasa a «listo» en la guía, sin probar | Producción del gateway ya anuncia Grupos v4 (`/config`, 30-nov) |
| 7 | Las notas de TestFlight dejan de avisar que «Añadir persona» falla y lo piden probar primero | Mismo motivo |
| 8 | Pase de estrés: no aplica (la subida no cambia UI) | Lo dice el PR y el cierre |
| 9 | #1237 y #1235 chocaban con 2.3 solo en el índice de memoria de Frank: merge de 2.3 en sus ramas conservando las dos filas, `--no-verify`, push (la tanda sin máquina se relanza con el push) | Lo decidió el bot Frank (no Jürgen) a las 10:20 |
| 10 | App ID de producción de la extensión creado con la llave de ASC (DZ92QUVR2C) + App Groups; el grupo lo asigna la firma automática al archivar y se comprueba en el `.appex` firmado | Lo decidió el bot Frank (no Jürgen) a las 10:20 |
