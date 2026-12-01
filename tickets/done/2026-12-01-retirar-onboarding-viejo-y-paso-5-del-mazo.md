---
id: 2026-12-01-retirar-onboarding-viejo-y-paso-5-del-mazo
status: done
priority: low
area: "onboarding, primeros pasos, grupos"
version: "2.4"
created: 2026-12-01
updated: 2026-12-01
source: "card «Retirar el onboarding de pasos viejo y no dar por hecho el paso 5 del mazo para quien ya usa Grupos» (hallazgo de cierres del 30-nov; Jürgen 1-dic: va a 2.4)"
---

# Retirar el onboarding de pasos viejo y dar por hecho el paso 5 a quien ya usa Grupos

## Qué pasaba

- **El onboarding de pasos ya no se alcanzaba.** Desde la bienvenida 2.3 el alta es la conversación de tres
  preguntas, y desde el 30-nov también «Activar Yala completo» la usa. El onboarding de pasos (`OnboardingView`, 2.162
  líneas) solo seguía montado en el caso `.legacyOnboarding` de la activación, que pide una sesión privada viva. La
  hoja de activación solo monta esa pantalla sin sesión privada (`ContentView`, `.presentFullModeActivation`: con
  sesión privada abre la vuelta a Yala completo). Y `-uitest-onboarding` ya monta la conversación.
- **El paso 5 del mazo («Divide gastos con tu grupo») no se daba por hecho a quien ya estaba en un grupo** en dos
  casos: al tocarlo, porque solo miraba si había visto la intro de Grupos (el invitado por enlace la marca directo en
  disco y la app no se entera hasta reabrir); y al volver al Panel desde Grupos, porque la página sigue montada y no
  volvía a mirar.

## Qué cambia

- Se retiró el onboarding de pasos con lo que solo él usaba: la vista, cuatro ficheros de lógica
  (`OnboardingNextEnablement`, `OnboardingPrefillResolver`, `OnboardingAccountNameLogic`,
  `OnboardingTelemetryEventBuilder`), la planificación de pasos y la selección del propósito (se quedan
  `OnboardingStep` y `OnboardingUsageMode`, que usan el embudo y la conversación), sus 55 textos en los 16 idiomas y
  las pruebas que solo lo probaban a él. `.legacyOnboarding` queda como red: cierra la hoja sin tocar nada.
- El paso 5 se da por hecho si la persona está en algún grupo: al tocarlo (sale «Ya conoces Grupos. Seguimos con el
  paso 6.») y al volver al Panel desde otra pestaña.

## Pruebas

- `YalaTests/OnboardingViejoRetirado/`: la prueba de que la activación nunca abre `.legacyOnboarding`, que nada monta
  `OnboardingView(`, que las 55 claves se fueron de los 16 idiomas y de `L10n`, la red de la activación, y el paso 5
  (tabla de la entrada y su cableado en el Panel).
- `YalaUITests/OnboardingViejoRetirado/Paso5ConGruposUITests`: con grupos y el mazo en el paso 5, el paso sale hecho.

## Guion para el iPhone (opcional)

El simulador no puede crear ni unirse a un grupo con la app abierta, así que estos dos caminos solo se ven en un teléfono:

1. Instalación nueva con Primeros pasos a medias (antes del paso 5).
2. Ir a Grupos y unirse a un grupo con un enlace de invitación.
3. Volver al Panel: el mazo ya no está en «Divide gastos con tu grupo»; Grupos sale hecho en la fila de pasos.
4. Variante: con el mazo en el paso 5 y la app recién abierta tras unirse por enlace, tocar el paso: sale «Ya conoces
   Grupos. Seguimos con el paso 6.» en vez de la intro de Grupos.

## Queda

- El PR va en borrador contra 2.3 y se pasa a la 2.4 cuando exista (decisión del 1-dic: la 2.3 está por salir).
