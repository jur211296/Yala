---
id: 2026-12-29-paridad-bienvenida
status: done
priority: medium
area: "web, panel, settings"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Onboarding.tsx
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/i18n/
  - webapp/src/client/i18n/areas/panel.ts
  - webapp/src/worker/onboarding.ts
---
# Paridad app y web: La primera vez en la web

**Qué gana la persona.** Primeros pasos, tutoriales y un Panel vacío que no manda al iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bienvenida`: ahí está cada diferencia con su captura.

## Arreglos

### El alta de la web pregunta menos y guía menos después (AJU-24, media)

- **En el iPhone:** Pregunta tu nombre, para qué quieres Yala (dinero o solo gastos), el tipo de cuenta, ayuda para calcular el saldo y categorías con su lista completa; luego Primeros pasos e importar el último mes.
- **En la web:** Tres pasos: moneda, cuentas y categorías. Sin nombre, sin «solo gastos», sin tarjeta de crédito y sin calcular el saldo. Después, el Panel vacío propone crear cuenta, registrar e importar.
- **Arreglo:** Añadir nombre y «Solo anotar mis gastos», y la tarjeta de crédito.
- **Nota:** La web permite varias cuentas de golpe; la app, una.
- **Código iPhone:** `Yala/App/Views/Onboarding/OnboardingView.swift:270`, `Yala/App/Views/Onboarding/OnboardingView.swift:545`, `Yala/App/Views/Onboarding/OnboardingView.swift:977`, `Yala/App/Views/Onboarding/Importar24/ImportarUltimoMesView.swift`
- **Código Web:** `webapp/src/client/app/Onboarding.tsx:150`, `webapp/src/client/app/Onboarding.tsx:186`, `webapp/src/client/app/Onboarding.tsx:258`

### No hay tutoriales y los primeros pasos de la web son solo tres (AJU-25, media)

- **En el iPhone:** Una lista de primeros pasos y una sección de tutoriales en Ajustes.
- **En la web:** El Panel sin registros propone crear cuenta, registrar e importar; desaparece con el primer registro. No hay tutoriales.
- **Arreglo:** Enlazar en Ayuda las guías de la web de Yala y añadir una lista corta de primeros pasos.
- **Código iPhone:** `Yala/App/Views/Settings/TutorialsListView.swift`, `Yala/App/Views/Onboarding/PrimerosPasos/RecordTutorialView.swift`, `Yala/App/Views/Profile/ProfileView.swift:2074`, `Yala/App/Views/Panel/PanelView.swift:293`, `Yala/App/Views/Panel/SetupChecklistCard.swift:17`
- **Código Web:** `webapp/src/client/i18n/areas/panel.ts:59`, `webapp/src/client/app/ajustes/Listas.tsx:675`, `webapp/src/client/app/Panel.tsx:389`

### Sin cuentas, la web manda a crearlas en el iPhone (PANEL-48, baja)

- **En el iPhone:** Ofrece crear tu primera cuenta ahí mismo.
- **En la web:** Dice «Todavía no tienes cuentas. Créalas en tu iPhone.», aunque la web sí deja crearlas.
- **Ejemplo, y prueba de cierre:** Borras tu única cuenta y conservas registros: sale ese texto.
- **Arreglo:** Web: cambiar el texto y poner el botón «Crear cuenta».
- **Nota:** Ticket del 28-dic: sigue abierto.
- **Código iPhone:** `Yala/App/Views/Panel/PanelAccountChipsRow.swift:213`, `Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift`, `Yala/App/Views/Panel/PanelAccountsSection.swift:25`
- **Código Web:** `webapp/src/client/app/Panel.tsx:276`, `webapp/src/client/i18n/es.ts:75`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-882)

- **AJU-24.** El alta de la web pregunta el nombre y para qué quieres Yala, y guarda los dos en la cuenta con la función que ya había
  (`web_apply_pref`, sin SQL nuevo). «Solo anotar mis gastos» crea una cuenta sin saldo. La tarjeta de crédito entra con lo que debes, y
  cada tipo de cuenta explica qué saldo poner.
- **AJU-25.** Primeros pasos en el Panel: los de la app menos el de la pantalla de inicio. Se marcan con los datos de la cuenta, siguen
  después del primer registro y se pueden cerrar. Quien ya usaba la web no los ve. En Ayuda, «Tutoriales» abre las guías de la web de
  Yala, que solo están en español; en los demás idiomas lo dice.
- **PANEL-48.** Con registros y sin cuentas, el Panel ofrece «Crear cuenta» ahí mismo.

Pruebas: `webapp/test/paridad3-navegacion-bienvenida/`. Capturas: `capturas/2026-12-30-paridad3-navegacion-bienvenida/`.
