---
id: 2026-12-29-rendimiento-lote-5
status: backlog
priority: medium
area: "panel, groups, performance"
created: 2026-12-29
updated: 2026-12-31
source: Análisis de rendimiento en el iPhone 14 (YAL-845).
toca: Yala/App/Models/AppRouter.swift, Yala/App/Views/Shared/RouterConsumer.swift, Yala/App/Views/Panel/BudgetsWidget.swift, Yala/App/Views/Panel/PanelView.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/ViewModels/GroupDetailViewModel.swift, Yala/Services/CloudSync/CloudAuthService.swift, YalaTests/, qa/coverage/
---
# Volver al Panel y abrir un grupo: pausas de 0,3-0,4 s y esqueleto encima de los gastos

**Decidido por Jürgen (30-dic-2026).** Los seis arreglos de fluidez se hacen en dos sesiones. Este va en la segunda sesión, con los otros cuatro (lotes 3 a 6).

**Qué ve la persona.** Cada vez que vuelve al Panel desde otra página hay una pausa corta. Al abrir un grupo, durante unos cuadros se ve el esqueleto gris encima de los gastos reales.

La medición: `docs/rendimiento/2026-12-29-iphone14/` (iPhone 14, iOS 27.2, Yala Dev en Release-Dev, 3.100 movimientos de muestra, 29-dic-2026, todo por Wi-Fi). Las cifras son «peor congelamiento» del hilo principal.

**Medido.** Volver al Panel: entre 249 y 399 ms en dieciséis vueltas, mediana 319 (la 2.3.1 daba 397). Abrir la Bandeja: 461 ms. Abrir un grupo: 393 ms. Volver de segundo plano: 138 y 144 ms, mejor que los 218 de la 2.3.1.

Desplazar el Panel: 15,7, 27,5 y 38 ms de tirón por segundo (Apple llama crítico a más de 10), 48-54 cuadros por segundo. Es la vista que peor se desplaza.

**Causas.**
- `AppRouter.markReady` (`AppRouter.swift:144`, desde `RouterConsumer.swift:49`) sube la revisión del router y repinta a quien la escucha: 18-38 ms por vuelta.
- `SmallCardMinHeightLayout` mide dos veces cada tarjeta pequeña (`BudgetsWidget.swift:369` y `:377`): 20-65 ms por vuelta, también con el Panel oculto o tapado por una hoja.
- La gráfica y «Últimos registros» del Panel se evalúan al irse a otra página.
- En el grupo, `canCurrentUserParticipate` (`GroupDetailViewModel.swift:131`) lee la sesión en el Llavero cada vez que el `body` pregunta (`CloudAuthService.swift:228`): ~33 ms al abrir y ~22 al volver.
- **Parpadeo del grupo:** `.yalaSkeleton(!viewModel.isReady)` (`GroupDetailView.swift:400`) se funde encima de los gastos mientras la pantalla entra. En el vídeo dura unos 0,2 s (118,58-118,79 s).

**Antes de tocar el desplazamiento del Panel, medirlo otra vez:** esas cifras son con la Gota de antes, y el teléfono se quedó sin batería para repetirlas con la nueva.

**Propuesta.** `markReady` no avisa si no hay nada en cola. La medida de las tarjetas se guarda en el `cache` del `Layout`. La sesión se lee una vez por carga. Si el grupo ya tiene datos en el teléfono, entra sin esqueleto.

**Listo cuando**, en el iPhone 14 con la misma semilla y mediana de 3: volver al Panel ≤ 250 ms desde las cinco páginas, abrir un grupo ≤ 300 ms, y en el vídeo de abrir un grupo con datos no aparece el esqueleto. Los avisos y ofertas siguen saliendo (tests del router).

## Estado (31-dic-2026)

**Código hecho y probado, sin medir en el iPhone 14** (YAL-913): el teléfono estuvo `unavailable` toda la sesión. El ticket sigue en backlog hasta tener las cifras.

**Qué cambió.** El router no avisa con la cola vacía, las tarjetas pequeñas guardan su medida, la sesión se lee una vez por carga y un grupo con datos en el teléfono entra sin esqueleto. El desplazamiento del Panel no se tocó.

**Falta.** En el iPhone 14, mediana de 3: volver al Panel ≤ 250 ms desde las cinco páginas, abrir un grupo ≤ 300 ms y el vídeo de abrir un grupo. Volver a medir el desplazamiento del Panel antes de tocarlo. Todo listo para correrlo: `docs/rendimiento/2026-12-30-arreglos-resto/scripts/medir.sh`, con las dos builds en `~/Claude/entregas/2026-12-31-rendimiento-arreglos-resto/` de la Max (`antes/` y `despues/`). La card de la medición es YAL-952.
