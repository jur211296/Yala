---
id: 2026-11-30-activar-parte-personal-bienvenida-2-3
status: done
priority: high
area: "onboarding, grupos, activación"
version: "2.3"
created: 2026-11-30
updated: 2026-11-30
source: "card «Activar la parte personal desde una cuenta de solo Grupos usa el onboarding viejo de 4 pasos, no la bienvenida 2.3» (QA guiado de la build 13; Jürgen la pasó a 2.3 el 30-nov)"
---

# Activar la parte personal desde solo Grupos abre la bienvenida 2.3

## Qué pasaba

Quien usa Yala solo para Grupos y toca «Activar Yala completo» veía el onboarding viejo de pasos («Empecemos a
organizar tu dinero», «Paso 1 de 6») en vez de la conversación de tres preguntas de la bienvenida 2.3 (Y23-04). Visto
en el iPhone 14 el 14-nov.

## Qué cambia para la persona

- Tras elegir dónde viven sus datos (iCloud privado o cuenta en la nube), Yala le pregunta en chat su nombre, su
  moneda y qué quiere llevar, con la tarjeta «Tu Yala» llenándose arriba y el pie «En tu iCloud» o «En tu cuenta de
  Yala» según lo que eligió. Es la misma conversación del alta: sin pantallas ni textos nuevos.
- Propone el nombre de su cuenta de Apple o Google y, si no lo trae, el que usa en Grupos. La moneda, la de su región,
  con «Otra moneda» para cambiarla. Tras «Restaurar» sin datos completos pregunta todo, como la bienvenida.
- Lo que va detrás no cambia: la pregunta de si sus gastos de grupo se ven en lo personal y, en la nube, la
  activación de la cuenta, que sigue yendo antes de guardar nada personal.
- Al terminar llega al Panel con el mazo de Primeros pasos: la conversación ya no crea cuenta, así que la primera es
  el paso 1, como en el alta.
- **Arreglado por el camino:** en un teléfono que tuvo Yala antes de 2.3, terminar la activación cerraba la app (la
  barra de pestañas cambiaba de forma dos veces en el mismo instante). Ningún test llegaba hasta el final de la
  activación, así que no se había visto.

## Qué se tocó

- `WelcomeConversationView`: dos parámetros nuevos con valor por defecto (el alta no cambia). `registrationMode`
  (`.fullActivation` no cuenta como alta nueva ni en el embudo ni en «registro completado») y `beforeCommit` (quien
  la monta recibe el guardado y lo corre en su orden).
- `FullModeActivationView`: el onboarding de la activación monta la conversación; al terminar, marca la instalación
  para Primeros pasos (solo activaciones nuevas, no tras restaurar) y guarda la barra por defecto una vuelta después
  de encender la sesión privada, con un margen de 0,4 s (`FullModeActivationTabBarReset`).
- `FullModeActivationFlowLogic`: `livesInYalaAccount`, `proposedName`, `opensPrimerosPasos` y la espera de la barra.
- El recorrido `legacyOnboarding` (sesión que no es solo Grupos) sigue con el onboarding de pasos: no se tocó.

## Pruebas

- `YalaUITests/ActivarParteQAGuiado23/ActivarParteConversacionUITests`: la activación abre la conversación (y no el
  onboarding de pasos), y la conversación entera termina en el Panel con el mazo. Verde. Con el código de antes del
  arreglo de la barra, la app se cerraba (2 de 2); con la barra nueva ya guardada no (control). Mutante sin las marcas
  del mazo: rojo («no salió Primeros pasos»).
- `YalaTests/ActivarParteQAGuiado23/ActivarParteConversacionTests`: la lógica nueva y el cableado (la conversación
  entrega su guardado, el embudo se salta la activación, las marcas antes del Panel, la barra después del eje).
- Ajustados a la conversación: `FullModeActivationChooserUITests` (4 casos), `WidgetEntryToPanelUITests` (el caso de
  solo grupos), `UsageModeUITests` (las negativas miran también la conversación) y dos source-scans de
  `FullModeActivationFlowLogicTests`.
- Retiradas: `OnboardingFlowUITests`, `OnboardingPurposeStepUITests` y `BalanceCalculatorReopenUITests`, con su
  ayudante `launchIntoFullActivationOnboarding`: entraban al onboarding de pasos por la activación, que ya no lo
  monta. La lógica de esos pasos conserva sus unitarios; la calculadora del saldo sigue en el formulario de cuenta
  con los suyos (`BalanceCalculatorInputLogicTests`).

## Evidencia

`~/Claude/entregas/2026-11-30-activar-parte-personal-con-bienvenida-2-3/evidencia/`: `antes.png` (onboarding de
pasos), `despues.png` (la conversación con «En tu iCloud»), `despues-2.png` (las tres respuestas), `despues-3.png`
(el Panel con el mazo).

## Para la build 14 (opcional, no bloquea)

En el iPhone 14 con una cuenta de solo Grupos: Ajustes → «Activar Yala completo» → la opción de la nube → aceptar →
contestar las tres preguntas → «Entrar a Yala». Debe quedar en el Panel con el mazo, sin cerrarse, y con lo personal en la
cuenta de Yala. Es la única rama que el simulador no recorre (la activación de la cuenta en el servidor).
