---
id: 2026-12-03-destrabar-pr-bandeja-ia-liviana
status: done
priority: high
area: inbox-ai-light-layer
created: 2026-12-03
updated: 2026-12-03
source: encargo 2026-12-03-destrabar-pr-bandeja-ia-liviana (sobre el PR de la capa de IA liviana de la Bandeja, lote L10)
card: tablero-destrabar-el-pr-de-la-capa-de-ia-liviana-pohl
---

# Destrabar el PR de la capa de IA liviana de la Bandeja, y que exija el permiso de IA

## Qué cambia para quien usa la app

- **Sin el permiso de IA aceptado en su texto vigente, la Bandeja no manda nada a la IA**: ni por Apple Pay, ni por el
  aviso del banco, ni por el correo del banco. El borrador se queda con la lectura local, sin nombre limpio, sin
  categoría ni cuenta sugeridas y sin «¿Es tu pago X?» de la IA (decisión de Jürgen del 3-dic, opción A). Con el
  permiso, todo sigue como en el lote L10.
- Si la persona retira el permiso mientras la IA contesta, el cargo siguiente ya no sale.

## Qué se tocó

- `BandejaIAServicio`: `permisoIA` (mismo nombre y misma lectura que `ApplePayIASugerencia.permisoIA`, del PR de legal y
  privacidad: `AIConsentRevision.hasCurrentProcessingConsent()`), mirado en `lanzar` y otra vez en `ordenar`. Sin
  permiso, `lanzar` devuelve `true` (la capa toma el cargo y no hace nada) para que Apple Pay no caiga en la sugerencia
  de 2.3, que también habla con la IA.
- `UITestHooks.materializeBandejaIAApple`: la espera de la semilla reintenta el drenaje en vez de repetir su condición
  (`isImportQuiescent && PrivateSessionMark.hasPrivateSession()`). Era una espera de prueba, no un consumidor de la
  lectura conservadora: con eso el censo de `PrivateSessionMarkTests` vuelve a 21 sin tocar el escáner ni su número.
- `BandejaIACapaLivianaUITests`: el caso con capa lanza con `-uitest-ai-consent`.
- `BandejaIAServicioTests`: sin permiso, cero llamadas por cada camino; con permiso, una; y el caso de Apple Pay que no
  cae en la sugerencia de 2.3. Mutante (quitar las dos comprobaciones): caen los cuatro casos de «sin permiso».

## Fuera

- El aviso en la Bandeja para aceptar el permiso: card `tablero-bandeja-aviso-para-aceptar-el-permiso-de-121f` (2.3.1).
- La lectura del correo del gateway gana un campo (`merchant_name`) en una llamada que ya existía; no es una llamada nueva.
