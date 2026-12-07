Yala
# Verificación en dos dispositivos del logo del catálogo elegido a mano en Modo Nube, con la build 4 de 2.3.1
---
toca: docs/qa/verificacion-logo-modo-nube-2-3-1/, YalaUITests/VerificacionLogoModoNube231/, tickets/backlog/2026-12-06-verificacion-logo-modo-nube-2-3-1.md, tickets/done/2026-12-06-verificacion-logo-modo-nube-2-3-1.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/subida-testflight-2-3-1-logo-y-flujo
---

Pedido de Jürgen (6-dic, 23:04 Lima): «Encolemos todo lo que se necesite para cerrar 2.3.1». Esta sesión comprueba en dos dispositivos que el logo del catálogo elegido a mano en un pago planificado viaja en Modo Nube. Esta sesión no arregla nada de la app: comprueba y reporta.

## Contexto
- El arreglo es el PR #1359 (columna `brand_logo_id`, manifest 14). Dan desplegó `g41_01` en staging y producción, y los dos gateways dan `"manifestVersion":14`. Card: «El logo del catálogo elegido a mano en un pago planificado viaja a tus otros dispositivos en Modo Nube» (in qa).
- La build 4 de 2.3.1 se subió a TestFlight el 6-dic a las 23:02 (sesión `Yala/subida-testflight-2-3-1-logo-y-flujo`, PR #1361).
- No es la foto propia del pago (esa viaja desde el manifest 7). Es el logo del catálogo que se elige a mano en el editor del pago planificado (`brandLogoID`).

## Paso 0 — que la build 4 exista y el servidor esté listo
1. Lee el cierre de la subida (`gh pr view 1361` y su cuerpo). Si la build 4 no quedó «Lista para probar» en TestFlight o el cierre trae `BLOQUEANTE:`, no sigas: checkpoint y `BLOQUEANTE:` con el motivo.
2. Solo lectura: `curl` a `/config` de los dos gateways (manifest 14) y `bash qa/cloud/g41_01-remote.sh staging state`. Si algo no está, `BLOQUEANTE:` y «Despliegue para Dan»; no despliegues.

## Qué se pide
1. **Dos simuladores en la Max con Yala Dev contra staging** (tienes permiso para el segundo; tope 2), las dos con la misma cuenta de prueba de staging (`test@yala-app.pe`) en Modo Nube. En el primero, crea un pago planificado `PRUEBA-logo-…` y elígele a mano un logo del catálogo. En el segundo, comprueba que aparece el mismo logo. Después cambia el logo en el segundo y comprueba que vuelve al primero. Por último, quita el logo y comprueba que se quita en los dos. Capturas de cada paso.
2. **El iPhone 14 por DeviceMCP con TestFlight**: esta es la única sesión que puede actualizar el iPhone 14 a la build 4 por TestFlight. Actualízala ahí, sin desinstalar ni reinstalar. Abre Yala y comprueba solo lectura: arranca, entra sin pedir sesión de nuevo y los pagos planificados existentes enseñan su logo como antes. Si la cuenta de Jürgen del iPhone 14 está en Modo Nube y hace falta para el cruce, puedes crear **un** pago `PRUEBA-logo-…` (nunca en Compartido ni en grupos), elegirle un logo, comprobarlo y borrarlo. Si no está en Modo Nube, no cambies el modo: anótalo.
3. Si el logo no viaja, mídelo contra producción y staging, anota en qué paso falla y abre ticket y card; no lo arregles. `preguntar-bot` si hace falta decidir.
4. Si todo pasa, la card del logo pasa a done con comentario y capturas. Si no, queda en «in qa» con lo que falló.
5. Entrega: artifact visual de Claude con cada paso, capturas, el resultado en la build 4 y la lista de datos `PRUEBA-` creados y borrados. Informe también en `docs/qa/verificacion-logo-modo-nube-2-3-1/`.

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El iPhone 14 de QA tiene la cuenta REAL de Google de Jürgen, con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio. Antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos.
- Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las cuentas de prueba de staging (`test@yala-app.pe`).
- El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
- Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`. Si está ocupado, sigue con otra cosa o con el simulador; no reintentes en bucle.

## Máquina y dispositivos
- Max. Dos simuladores como tope y el iPhone 14 por DeviceMCP. Pipeline serial: build con `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar.

Presupuesto de pruebas de interfaz:
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de
  bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma
  máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. Nada de producción, App Store Connect ni despliegues. Nada de Compartido ni grupos.

## Cómo se sabe que está bien
- El logo elegido a mano cruza en los dos sentidos entre los dos simuladores y se quita en los dos, con capturas.
- El iPhone 14 quedó en la build 4, con los datos de Jürgen intactos y cero datos `PRUEBA-` al cerrar.
- La card del logo en done, o en «in qa» con lo que falló.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cómo trabajar (común a los lotes de cierre de 2.3.1)
- Base y PR a `2.3.1`. Trabaja en tu worktree; no hagas checkout en ~/Yala ni toques sus `.ckdb` sin commitear.
- Pipeline serial: limpiar (simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen) → build con `xcodebuild -jobs 2` sin simulador encendido → encender → probar → apagar y borrar los datos del simulador. Antes de compilar mira la carga: si otra sesión compila en la misma máquina, espera en tramos cortos con aviso.
- DerivedData y cachés: al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar. No toques los de una sesión viva. Si el borrado falla, dilo en el cierre.
- Gate después del CI del PR anterior: justo antes del gate mira si el PR anterior a 2.3.1 sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si 2.3.1 no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.
- Tests nuevos en la subcarpeta propia que dice `toca:`. Cada ticket nuevo es un archivo en `tickets/backlog/` con su nombre, y cada ticket nuevo lleva card en el tablero (crea la card o enlaza la que ya exista; `tablero listar --proyecto Yala --version 2.3.1`).
- Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA. Deja el PR en auto-merge y cierra sin esperar el CI. Nunca «mergea si está verde».
- No te saltes pasos ni inventes accesos o credenciales: si te falta algo, `preguntar-bot`.
- Ningún despliegue desde la sesión (servidor, Supabase, CloudKit, Worker, Sentry, App Store Connect, Vercel). Si un arreglo necesita uno, deja en el cierre una línea «Despliegue para Dan: …» con el comando exacto, y el código que lo necesita queda detrás de lo que ya hay, sin romper nada si no se despliega.
- Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano), con antes y después de cada punto, capturas cuando se ve, y lo que queda para Jürgen. Capturas en `capturas/` del worktree (`antes.png`, `despues.png`) con sus rutas en el resumen.

## Cierre
Cierra sola con `/cerrar-total`. El cierre incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo, o «Nada»), y por cada card del lote: hecha, o qué falta y por qué. Al cerrar, apaga y limpia los simuladores que usaste.

## Paso 0 — resuelto (7-dic-2026, 05:51–06:12 Lima, en la Max)

- **Build 4:** el cierre de la subida (PR #1361, mergeado) no trae `BLOQUEANTE:`; procesada VALID. En el iPhone 14,
  `devicectl` da Yala 2.3.1 (4): TestFlight la había instalado sola.
- **Servidor (solo lectura):** `/config` de staging y producción → `"manifestVersion":14`; `g41_01-remote.sh <staging|production> state`
  (por `ssh mini`, el PAT solo vive allí) → `brand_logo_id`, `text`, nullable, en los dos.
- **Cruce entre dos simuladores: no se hizo.** Google pide la contraseña de `test@yala-app.pe` en el simulador y no está
  en ninguna máquina. Consultado al bot: opción B — medir el viaje con el arnés E2E de staging (dos stores, usuario A)
  y usar el iPhone 14 como equipo visual solo si Yala Dev ya tiene esa sesión.
- **Yala Dev del iPhone 14 no aplica como segundo equipo:** el arnés escribe como `i5-user-a@test.yala` (contraseña), y
  Yala Dev solo entra con Apple o Google; nunca vería esos datos. No se tocó Yala Dev.
- **Arnés en la Max, no en la Mini:** la Mini tenía otra sesión de Yala viva con sus simuladores. La contraseña del
  usuario A viajó por `ssh` solo a la variable de entorno de la corrida, sin escribirse en disco.
- **La prueba E2E es temporal:** `YalaTests/` queda fuera del `toca:`; se corrió, se borró y su fuente queda en
  `docs/qa/verificacion-logo-modo-nube-2-3-1/LogoCatalogoNubeStagingE2ETests.swift.txt`.
- **Pago `PRUEBA-` en la cuenta de Jürgen: no se creó.** Está en Modo Nube, pero el único otro equipo con su cuenta es su
  teléfono personal, que no se usa: no habría cruce que medir.
