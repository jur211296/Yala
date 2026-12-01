---
id: 2026-12-01-grupos-solo-crear-cuenta-con-google
status: done
priority: high
area: "grupos, inicio de sesión, bienvenida"
version: "2.3"
created: 2026-12-01
updated: 2026-12-01
source: "card «Grupos › «Solo crear mi cuenta» con Google se queda en «Conecta tu cuenta» girando sin fin» (tablero-grupos-solo-crear-mi-cuenta-con-google-s-v8pg), hallazgo H5 del barrido de la 2.3 en el iPhone 14 antes de la build 15"
---

# «Solo crear mi cuenta» con Google ya no se queda girando en «Conecta tu cuenta»

## Qué pasaba

Un usuario nuevo que llegaba por Grupos con Google no podía entrar. Camino: bienvenida › «Dividir gastos con amigos» ›
«Entrar con Google» › «Solo crear mi cuenta» (o «Crear mi primer grupo») › hoja de Google › vuelve a «Conecta tu
cuenta» con el indicador girando para siempre; solo quedaba «Cancelar». Por la puerta principal, la misma cuenta
entraba en segundos.

## Causa, medida

Con trazas temporales en el iPhone 14 (Yala Dev de `origin/2.3`, staging, 1-dic 14:14; log en
`~/Claude/entregas/2026-12-01-grupos-solo-crear-cuenta-con-google-2-3/evidencia/consola-antes.log`):

1. Al presentarse con Google ya elegido en la vitrina, la hoja hace `onAppear` → `onDisappear` (7 ms) → `onAppear`
   (32 ms) con el mismo estado.
2. El `onDisappear` cancelaba la tarea del inicio de sesión. Google se abría igual (su SDK no mira la cancelación) y la
   persona elegía su cuenta.
3. El canje con Supabase salía `NSURLErrorCancelled` (-999), y la tarea terminaba en `guard !Task.isCancelled` sin
   apagar el indicador. Si el canje hubiera entrado, habría terminado en el mismo `guard` sin avisar a nadie.

**No es el gateway**: `/account/exists` contestó en 1,2 s cada vez que se llegó a llamar. Tras «Vuelve a abrir Yala»
la hoja no lanza Google sola, y por eso el caso no se ve por ese camino ni por la puerta principal.

## Qué cambia para la persona

- «Solo crear mi cuenta» y «Crear mi primer grupo» con Google entran: medido en el iPhone 14, de «Continue» en Google
  a la siguiente pantalla en ~3 s (canje 0,8 s, consulta de la cuenta 1,9 s), y a Grupos vacío tras el consentimiento
  y el nombre.
- Si la consulta de la cuenta no vuelve en 20 s, la hoja sale con su mensaje de error de siempre y los dos botones;
  reintentar no vuelve a pedir Google (la sesión ya está abierta), solo repite la consulta.
- «Cancelar» corta en el acto, como antes.

## Qué se tocó

- `GroupsSignInView`: la tarea vive en `GroupsSignInTaskOwner`, que solo la cancela si la hoja sigue sin verse 600 ms
  después de desaparecer, o en el acto con «Cancelar». La consulta posterior pasa por `GroupsSignInCeiling` (20 s);
  vencido, el error reintentable. El reintento con sesión abierta conserva su origen y no firma otra vez. Con un inicio
  de sesión ya en vuelo, la hoja que reaparece no arranca otro.
- Sin textos nuevos y sin tocar `CloudAuthService` ni `CloudIdentityDiscovery`.

## Pruebas

- `YalaTests/GruposSoloCrearCuenta/GruposSoloCrearCuentaTests.swift`: el parpadeo no cancela y el cierre real sí;
  «Cancelar» es inmediato; el techo devuelve `nil` sin esperar al trabajo colgado; y el cableado de la vista (el
  `onDisappear` delega, una sola espera del descubrimiento y va por el techo, el reintento no firma).
- En el iPhone 14: antes, girando sin fin (`evidencia/antes.png`); después, dentro de Grupos (`evidencia/despues.png`).
- Activar la parte personal desde solo Grupos, en la nube, con la conversación de la bienvenida (lo nuevo de la build
  14): pasa en el iPhone 14 (conversación con «En tu cuenta de Yala» → «Activando tu cuenta», 3 s → Panel con Primeros
  pasos 1 de 7, sin cierre de la app). Capturas `evidencia/activar-parte-1-conversacion.png` y `-2-panel.png`.

## Fuera

- Tras «Vuelve a abrir Yala» en la puerta de Grupos se pierden el proveedor preelegido y «Solo crear mi cuenta» (sale
  «Nuevo grupo»): card `tablero-grupos-tras-vuelve-a-abrir-yala-en-la-pu-r6pm`.
- El techo no cubre el canje con Supabase (lo acota `URLSession`) ni la hoja de Google (tiempo de la persona).
