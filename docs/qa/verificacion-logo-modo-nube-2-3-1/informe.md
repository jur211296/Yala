# Verificación del logo del catálogo en Modo Nube con la build 4 de 2.3.1

Hecha el 7-dic-2026, de 05:51 a 06:15 (Lima), en la Max.

## Veredicto: el logo viaja

El logo del catálogo que eliges a mano en un pago planificado llega al otro equipo en Modo Nube. Pasó al elegirlo,
al cambiarlo desde el otro equipo, al quitarlo y al volver a automático. La prueba corrió contra staging con dos
almacenes de la app y la misma cuenta. **El cruce visual entre dos pantallas no se hizo**: la parte que quedó probada
solo con datos se explica abajo.

El iPhone 14 tiene la build 4 de TestFlight, entra sin pedir sesión y sus pagos planificados enseñan su logo como antes.

## Paso 0: build y servidor

| Comprobación | Resultado |
|---|---|
| Cierre de la subida (PR #1361) | Mergeado, sin `BLOQUEANTE:`; build procesada sin avisos |
| `/config` del gateway de staging | `"manifestVersion":14` |
| `/config` del gateway de producción | `"manifestVersion":14` |
| Columna `scheduled_payments.brand_logo_id` en staging | `text`, nullable |
| Columna `scheduled_payments.brand_logo_id` en producción | `text`, nullable |

La columna se midió con `qa/cloud/g41_01-remote.sh <entorno> state` por `ssh mini`, porque la credencial de Supabase
solo vive en la Mini.

## El viaje del logo, contra staging

Prueba E2E con dos almacenes en disco (equipo A y equipo B) del mismo usuario de staging (`i5-user-a@test.yala`),
contra el Worker y la base de staging. Arnés de `CloudSyncE2EStagingTests`. Los dos almacenes bajaron antes todo el
corpus del usuario (11 y 10 páginas). El nivel de capacidad se dejó sin fijar: el 14 lo tuvo que anunciar el Worker.

| # | Paso | Qué vio el otro equipo | Resultado |
|---|---|---|---|
| 0 | Los dos equipos hablan con el Worker | Manifest anunciado: 14; nivel declarado: 14 | ✅ |
| 1 | A crea `PRUEBA-logo-2892CA82` y elige a mano Netflix | B: `brandLogoID = netflix` | ✅ |
| 2 | B lo cambia a Spotify | A: `brandLogoID = spotify` | ✅ |
| 3 | A quita el logo («Sin logo») | B: `brandLogoID = none` | ✅ |
| 4 | A lo vuelve a automático | B: `brandLogoID` vacío | ✅ |
| 5 | A borra el pago | B ya no lo tiene; 0 pagos `PRUEBA-logo-` vivos | ✅ |

Cada subida dio `applied` y cada bajada tardó 0,7 s. La prueba entera tardó 30,6 s (`Test run with 1 test … passed`).
Log: `e2e-staging.log`. Fuente de la prueba: `LogoCatalogoNubeStagingE2ETests.swift.txt`.

**En el servidor**, medido después en solo lectura: la única fila `PRUEBA-logo-%` de `scheduled_payments` es la de esta
prueba, con `brand_logo_id` vacío y `deleted = true`. Staging no admite borrar filas: la fila queda como lápida.

### Qué quedó probado solo con datos

- El logo viaja por el canal de la nube en los dos sentidos, y también «Sin logo» y la vuelta a automático.
- **No se vio en pantalla** que el otro teléfono pinte ese logo en la fila. Eso lo cubren otras dos piezas: el barrido de
  2.3.1 vio en el simulador que un logo elegido a mano se pinta y se queda (pasos 4-6 de
  `docs/qa/barrido-2-3-1-logo-y-flujo/informe.md`), y `LogoCatalogoNubeSyncTests` fija el aplicado del valor.
- La prueba no pasó por la pantalla de edición: escribió `brandLogoID` directo en el modelo, que es lo que guarda esa
  pantalla.

### Por qué no hubo dos simuladores

Para entrar en Yala Dev contra staging, el simulador pide la contraseña de Google de `test@yala-app.pe`, y no está en
ninguna máquina. La app solo entra con Apple o Google. El bot eligió la opción B: medir con el arnés y usar el iPhone 14
como segundo equipo solo si Yala Dev ya tenía esa sesión. No aplicó: el arnés escribe como el usuario A, que entra con
contraseña, y Yala Dev nunca vería esos datos. Yala Dev del iPhone 14 no se tocó.

## iPhone 14 con la build 4 de TestFlight

Solo lectura, sobre la cuenta real de Jürgen.

| Paso | Resultado | Captura |
|---|---|---|
| TestFlight: Yala 2.3.1, compilación 4, botón «Abrir» | Ya instalada (se actualizó sola). `devicectl` confirma 2.3.1 (4) | `capturas/iphone14-01-testflight-build-4.jpg` |
| Abrir Yala | Sale la hoja de TestFlight del primer arranque de la build; después, el Panel sin pedir sesión | `capturas/iphone14-02-arranca-sin-pedir-sesion.jpg` |
| Planificación › Pagos planificados | Cada pago con su logo: Grok, SUNAT, Prime Video, Supabase, Disney+, LCFC, Cloudflare, Claro, Oura | `capturas/iphone14-03-pagos-con-logo-1.jpg`, `capturas/iphone14-04-pagos-con-logo-2.jpg` |
| Ajustes › Dónde viven tus datos | «En tu cuenta de Yala» (Modo Nube). No se cambió nada | `capturas/iphone14-05-modo-nube.jpg` |

Lo único que se tocó fue «Más tarde» en el aviso «Nuevos registros automáticos», que solo lo cierra. No se creó ningún
pago `PRUEBA-` en su cuenta: el único otro equipo con ella es su teléfono personal, que no se usa, así que no había cruce
que medir.

## Datos de prueba

| Dato | Dónde | Creado | Borrado |
|---|---|---|---|
| Pago planificado `PRUEBA-logo-2892CA82` | Staging, usuario `i5-user-a@test.yala` | 06:10 | 06:10, lápida comprobada en el servidor |

En la cuenta de Jürgen (iPhone 14, producción): ninguno.

## Lo que no se tocó

Nada de la app, nada de producción, ningún despliegue. Ni Compartido ni grupos. Yala Dev del iPhone 14, tampoco.
