---
id: 2026-12-29-paridad-plan-gratis-mismas-reglas
status: done
priority: high
area: "web, app, settings"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Conciliador/ConciliadorLogica.swift
  - Yala/App/Logic/Conciliador/ConciliadorModelo.swift
  - webapp/src/client/app/CandadoProIPhone/CandadoProIPhone.tsx
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/app/Onboarding.tsx
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/worker/conciliador.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/onboarding.ts
---
# Paridad app y web: Plan gratis: las mismas reglas

**Qué gana la persona.** Los límites de cuentas y presupuestos y las pruebas gratis son iguales en los dos lados. Pide tu decisión.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-plan-gratis-mismas-reglas`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Los límites del plan gratis valen también en la web? Recomendación: sí. Hoy se puede saltar el límite creando desde la web lo que la app te pide pagar.
- ¿Qué puede probar gratis alguien que no es Pro? Recomendación: elegir una regla y contarla en la cuenta, no en cada aparato. La de la web convence más a quien está probando.

## Arreglos

### La web deja pasar los límites del plan gratis (AJU-01, alta)

- **En el iPhone:** Con el plan gratis puedes tener 4 cuentas y 3 presupuestos; al intentar crear otro sale la oferta de Pro.
- **En la web:** Crea todas las cuentas y presupuestos que quieras sin mirar tu plan. El alta en la web ya permite 5 cuentas.
- **Ejemplo, y prueba de cierre:** Plan gratis con 4 cuentas y 3 presupuestos: crear otro. App: no deja. Web: lo guarda.
- **Arreglo:** Decidir si el límite vale también en la web; si vale, comprobar plan y conteo al crear cuenta o presupuesto y en el alta, y enseñar el camino a Pro.
- **Nota:** Es una decisión de producto. El único sitio de la escritura web que mira el plan es la conciliación (conciliador.ts:91).
- **Código iPhone:** `Yala/App/Services/FeatureGateService.swift:31`, `Yala/App/Services/FeatureGateService.swift:32`, `Yala/App/Views/Settings/AccountsSettingsListView.swift:113`, `Yala/App/ViewModels/BudgetEditorViewModel.swift:35`, `Yala/App/Views/Settings/CuentasAjustes24/ArchivadasCuentas24View.swift:168`, `Yala/App/Services/FeatureGateService.swift:28`, `Yala/App/ViewModels/BudgetEditorViewModel.swift:234`, `Yala/App/Views/Planning/BudgetEditorView.swift:1263`, `Yala/App/Views/Planning/BudgetsListView.swift:417`
- **Código Web:** `webapp/src/worker/escrituraCatalogos.ts:234`, `webapp/src/worker/escrituraPlanificacion.ts:203`, `webapp/src/worker/onboarding.ts:29`, `webapp/src/client/app/Onboarding.tsx:24`, `webapp/src/worker/escrituraCatalogos.ts:348`, `webapp/src/worker/escrituraPlanificacion.ts:264`, `webapp/src/client/app/PresupuestoDetalle.tsx:852`

### Con el plan gratis, la voz y las fotos se prueban en la web y en la app no (AJU-07, media)

- **En el iPhone:** Dictar y leer fotos es solo de Pro: el plan gratis ve la oferta, salvo en la prueba de Primeros pasos.
- **En la web:** El plan gratis puede dictar o escribir 5 veces y leer 5 fotos antes de ver la oferta.
- **Ejemplo, y prueba de cierre:** Cuenta gratis, primera foto de un recibo. App: oferta de Pro. Web: la lee.
- **Arreglo:** Elegir una regla y usarla en los dos lados.
- **Nota:** El tope de 5 es de una sola vez por cuenta, no diario.
- **Código iPhone:** `Yala/App/Services/FeatureGateService.swift:40`, `Yala/App/Views/Panel/PanelView.swift:82`, `Yala/App/Views/Panel/PanelView.swift:304`
- **Código Web:** `webapp/src/client/app/apuntar/CapturaIA.tsx:113`, `webapp/src/client/app/apuntar/CapturaIA.tsx:248`, `gateway/src/policy.ts:55`, `gateway/src/policy.ts:56`, `gateway/src/ai/tasks.ts:72`

### La conciliación gratis es una sola vez en la app y una al mes en la web (AJU-08, media)

- **En el iPhone:** Una conciliación de regalo; después, solo con Pro.
- **En la web:** Una conciliación gratis cada mes; la siguiente pide Pro.
- **Ejemplo, y prueba de cierre:** Plan gratis, segunda conciliación en febrero tras una en enero. App: oferta de Pro. Web: la hace.
- **Arreglo:** Elegir una regla y contarla en la cuenta, no en cada aparato.
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorLogica.swift:82`, `Yala/App/Views/Accounts/Conciliador/ConciliadorEntradaFila.swift:116`, `Yala/App/Logic/Conciliador/ConciliadorLogica.swift:93`, `Yala/Resources/es.lproj/Localizable.strings:10554`
- **Código Web:** `webapp/src/worker/conciliador.ts:71`, `webapp/src/worker/conciliador.ts:111`, `webapp/src/client/i18n/areas/conciliador.ts:102`, `webapp/src/worker/conciliador.ts:103`, `webapp/src/worker/conciliador.ts:212`

### Pro no se contrata, ni se cambia, ni se canjea un código en la web (AJU-09, media)

- **En el iPhone:** Planes mensual y anual, mes o días gratis, ofertas con fecha límite, pasarse al anual, volver a Pro, «¿Tienes un código?» y gestionar o cancelar.
- **En la web:** Dice tu plan y hasta cuándo, y manda al iPhone con un código o un botón.
- **Arreglo:** Como mínimo, enseñar en la web la tabla de qué incluye Pro y la oferta vigente con su fecha. La compra web exige decidir una pasarela.
- **Nota:** La compra pasa por la App Store. Las ofertas dependen de lo que publique el servidor.
- **Código iPhone:** `Yala/App/Views/Settings/SubscriptionView.swift:156`, `Yala/Resources/es.lproj/OfertasPro.strings`, `Yala/App/Views/Subscription/OfertasPro/OfertasProViews.swift:40`, `Yala/App/Views/Subscription/ProTrialOfferSheet.swift`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:149`, `webapp/src/client/app/CandadoProIPhone/CandadoProIPhone.tsx:41`, `webapp/src/client/i18n/areas/ajustes.ts:62`

### La web no enseña qué incluye Pro (AJU-10, media)

- **En el iPhone:** Tabla «Qué incluye Yala Pro» con lo gratis y lo de Pro.
- **En la web:** Solo «Abrir Yala Pro en el iPhone».
- **Arreglo:** Añadir la misma tabla antes del candado.
- **Código iPhone:** `Yala/App/Views/Subscription/OfertaProBeneficios/OfertaProTodosLosBeneficiosPage.swift`, `Yala/Resources/es.lproj/OfertaProBeneficios.strings`
- **Código Web:** `webapp/src/client/app/CandadoProIPhone/CandadoProIPhone.tsx:47`

### Al terminar Pro, la web no te pide elegir qué cuentas conservas (AJU-11, media)

- **En el iPhone:** Eliges 4 cuentas y 3 presupuestos; el resto se archiva o queda inactivo.
- **En la web:** No pasa nada: sigues usando todas.
- **Arreglo:** Resolverlo junto con los límites del plan gratis.
- **Nota:** Depende de AJU-01.
- **Código iPhone:** `Yala/App/Views/Subscription/DowngradeResolutionSheet.swift:101`, `Yala/App/Views/Subscription/DowngradeResolutionSheet.swift:211`, `Yala/App/Views/Subscription/DowngradeResolutionSheet.swift:65`
- **Código Web:** `webapp/src/worker/lecturas/plan.ts`, `webapp/src/client/app/Cuentas.tsx:65`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-860)

- **AJU-01.** La web comprueba el plan al crear, reactivar o dar de alta: 4 cuentas y 3 presupuestos. Al llegar al límite lo dice y lleva a Yala Pro.
- **AJU-07.** 5 notas de voz o texto y 5 fotos de prueba, una sola vez por cuenta, también en la app. Se cuentan juntas las de la web y las del iPhone. Sin cuenta de Yala, las cuenta el teléfono.
- **AJU-08.** Una conciliación gratis al mes en los dos, contada en la cuenta. La primera en febrero después de una en enero se hace en los dos.
- **AJU-09 y AJU-10.** Ajustes de la web enseña qué incluye Pro y la oferta vigente con su fecha. La compra sigue en el iPhone.
- **AJU-11.** Al terminar Pro, la web pide elegir qué 4 cuentas y 3 presupuestos se conservan. Se puede dejar para más tarde.

Registrar por Siri con IA sigue siendo de Pro. Falta desplegar el gateway antes de publicar la app y la web.
