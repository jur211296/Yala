---
id: 2026-12-12-live-activity-cuenta-categoria-y-cierre
status: done
priority: high
area: live-activities
created: 2026-12-12
updated: 2026-12-12
source: encargo 2026-12-12-live-activity-cuenta-categoria-y-cierre (pedido de Jürgen del 12-dic, 08:10, tras pagar S/ 954.00 en «El Pv Miraflores M095 3»)
card: YAL-405
---

# Live Activity de Apple Pay: cuenta y categoría con la app cerrada, y que se vaya al vencer

## Qué cambia para quien usa la app

- **La tarjeta se va sola a los 5 minutos.** Si nadie la toca, desaparece de la pantalla bloqueada cuando sale la
  notificación de siempre. Antes se quedaba hasta abrir Yala o hasta 8 horas.
- **Con Yala cerrada, la tarjeta enseña la cuenta de la tarjeta con la que se pagó**, si Yala ya la reconoció antes en
  otro pago, y **la categoría que se usó la última vez en ese comercio**, aunque el nombre llegue con otro código de
  terminal («El Pv Miraflores M095 3» y «El Pv Miraflores M011 1» son el mismo comercio).
- **Al abrir Yala, una tarjeta que sigue en pantalla se pone al día** con lo que reconoció la Bandeja; si queda completa,
  pasa a «Editar» y «Guardar».
- **«Sin cuenta» ya no tapa una cuenta reconocida**: un gasto que hay que completar en su formulario enseña la cuenta y
  ofrece «Completar».
- **Coste**: mientras está en pantalla, la tarjeta ya no ocupa la isla dinámica (solo la pantalla bloqueada). Es lo que
  exige que iOS la retire sola.

## Paso 0 — medida (simulador iPhone 17 Pro, iOS 27.2, 12-dic)

(a) **Terminar la actividad al abrirla con `dismissalPolicy: .after(ahora + vida)`**: se queda en la pantalla bloqueada
con sus botones y **se retira sola a su hora** sin que la app corra (medido con vida de 120 s: abierta 17:03:05, en
pantalla a las 17:04:49, retirada a las 17:05:26; capturas `medida-1` y `medida-2`). Los botones **sí corren** sobre la
tarjeta terminada (`chronod`: «Successfully ran action GuardarApplePayLiveIntent») y el gasto se guarda, **pero iOS no
cambia el contenido de una actividad terminada**: un segundo `end` con contenido nuevo no llega a la pantalla (la app
registra «Ending activity…» y la tarjeta sigue en «Guardar»), así que «Deshacer» no aparecería. Solución medida: al
cambiar una tarjeta terminada, abrir otra igual con el estado nuevo y después retirar la vieja: los botones pueden porque
corren en la app como `LiveActivityIntent`, y la app delante también. Medido: «Guardar» pasa a «Guardado» con «Deshacer»,
y «Deshacer» a «Volvió a la Bandeja» (`medida-3`, `medida-4`); la puesta al día al abrir Yala pasa de «Sin cuenta / Sin
categoría» a cuenta, categoría, «Editar» y «Guardar» (`al-dia-1-antes`, `al-dia-2-despues`). **Desde segundo plano sin
botón iOS no deja abrir la nueva**: la primera versión retiraba antes y la tarjeta desaparecía; ahora la vieja se queda
como estaba hasta su hora. Capturas en `capturas/2026-12-12-live-activity-cuenta-categoria-y-cierre/`.
(b) La vista `isStale` mínima no hace falta: la tarjeta se retira; `barrer()` al volver a primer plano queda de red por si
iOS no la quitó a su hora.
(c) **Push de cierre desde el servidor (no construido)**: ya no hace falta. Lo que exigiría, por si se quiere la isla
dinámica de vuelta (tarjeta activa 5 minutos y cierre remoto): `Activity.request(…, pushType: .token)`, leer
`pushTokenUpdates` y mandar al gateway el token con la hora de retiro; el gateway programaría un envío APNs a esa hora
(`apns-push-type: liveactivity`, topic `<bundle>.push-type.liveactivity`, `{"aps":{"timestamp":…, "event":"end",
"dismissal-date":…}}`), con una cola o alarma por actividad y la llave APNs con Live Activities habilitadas.

## Decidido sin consultar

- Retiro al vencer **solo en la tarjeta de Apple Pay**; pago planificado y presupuesto siguen como estaban.
- Se acepta perder la isla dinámica mientras la tarjeta está en pantalla: es la condición para que iOS la retire sola.
- Clave tolerante por **igualdad** de palabras (no por inclusión), para no casar «Miraflores» con «Wong Miraflores».
- La cuenta de la tarjeta de Wallet manda sobre la de la sugerencia, como en la Bandeja.
- `refrescarSugerencias` apunta también los borradores de Apple Pay recientes que ya tienen cuenta y categoría.
- `qa/coverage/live-activities-2-4.json` se actualiza aunque no está en `toca:`: el contrato del repo lo exige en el mismo
  commit.

## Qué se tocó

- `LiveActivities24Logica`: reglas puras de retiro (`retiroApplePay`, `retirarAlVolver`) y de puesta al día (`ponerAlDia`).
- `LiveActivities24Gestor`: `abrirConRetiro`; `actualizar` de Apple Pay reemplaza la tarjeta si ya está terminada;
  `barrer` también quita las terminadas vencidas. En DEBUG, `-uitest-live-vida <s>` acorta la vida para medir.
- `LiveActivities24ApplePay`: clave tolerante (`palabras`, `buscar`) sobre `InboxMatchLogic.merchantTokens` sin las
  palabras con cifras; `ApplePaySinApp.resolver` (cuenta por `TarjetasConocidas`, nombre por `ApplePayNombresDeCuenta`);
  `alCrearBorradores` pone al día la tarjeta viva; `completar` y el fallo de «Guardar» ya no borran la cuenta
  (`pideFormulario`); `refrescarSugerencias` escribe los nombres de cuenta y apunta la sugerencia de los borradores de
  Apple Pay recientes que ya tienen cuenta y categoría.
- `LiveActivities24PruebaUI`: ganchos `-uitest-live-applepay tarjeta` y demos `applepay-antes`, `applepay-sin-app`,
  `applepay-al-dia`.
- Pruebas: `YalaTests/LiveActivities24/CuentaYCierre/LiveActivities24CuentaYCierreTests.swift`.

## Límites que quedan

- La categoría con la app cerrada solo aparece si Yala ya vio ese comercio con categoría (sugerencia apuntada). Un
  comercio nuevo sigue diciendo «Sin categoría» hasta que se abre la app.
- Si la IA de la Bandeja completa el gasto después de abrir la app, la tarjeta no se entera en ese momento; la próxima
  tarjeta de ese comercio sí.
