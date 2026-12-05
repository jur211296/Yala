---
id: 2026-12-04-gateway-codigo-de-gmail-direccion-con-digitos
status: done
priority: low
area: "gateway, correo del banco"
created: 2026-12-04
updated: 2026-12-05
card: tablero-lote-nocturno-c-gateway-codigo-de-gmail-i6dl
source: "resumen de las 18:00 del 2026-12-04 (hallazgo del código de Gmail)"
---

# El código de confirmación de Gmail se perdía si la dirección de reenvío tenía 8 cifras seguidas

## Qué pasaba

Gmail confirma una dirección de reenvío nueva con un código de 9 cifras que llega a nuestra dirección
(`auto+<10 caracteres>@yalainbox.com`). `gmailConfirmationCode` (`gateway/src/mail/gmail.ts`) lo busca en el asunto,
después tras un rótulo («Confirmation code: …») y, como último recurso, toma el único número suelto de 8 a 10 cifras
del cuerpo. El código de la dirección lleva cifras: si salían 8 seguidas, eran un segundo número suelto y el código se
perdía (la app se quedaba sin código que enseñar). Medido además en esta sesión: con un rótulo justo antes de la
dirección («Confirmation code sent to auto+k23456789m@…») se tomaban las cifras de la dirección como código.

## Qué se hizo (2026-12-05, lote nocturno C)

- Antes de buscar, se quitan del asunto y del cuerpo las direcciones de correo (la nuestra, el remitente o el
  destinatario citados, con o sin `<>` o `mailto:`), además de los enlaces, que ya se quitaban. Asunto y rótulo siguen
  primero.
- Pruebas en `gateway/test/mail.gmail.test.ts`: dirección con 8 cifras seguidas y el código en el asunto, en el cuerpo
  con rótulo (también con el rótulo pegado a la dirección) y sin rótulo (también con encabezados citados); dos números
  sueltos de verdad distintos siguen dando `null`. Las de cuerpo fallan sin el arreglo y pasan con él.

## La prueba «inestable» con dirección al azar

El encargo pedía averiguar cuál de dos pruebas fallaba de vez en cuando por la dirección al azar
(`correo-banco-gratis.test.ts` y `robustez-avisos-y-correo.test.ts`). **Medido: ninguna lo era.** 40 de 40 corridas en
verde, y forzando el código de la dirección (`2345678923`, `9999999999`, `abababab22`) las dos pasan: ninguna pone la
dirección en el cuerpo de un correo de Gmail, así que las cifras no las alcanzan. El único azar real era el choque con
la dirección «desconocida» fija `zzzzzzzzzz` de `correo-banco-gratis` (forzado, ese caso cae; 1 entre 31^10). Las dos
crean ahora su dirección con un código fijo (`k23456789m`), fijando `crypto.getRandomValues` solo mientras se crea; el
alfabeto, el largo y el generador de producción no cambian.

## Despliegue

Pendiente de Jürgen: `gateway/RUNBOOK.md`, «Pendiente (2026-12-05…)».
