Yala
# Ofertas de Yala Pro en la app: banda con fecha límite y «¿Tienes un código?»
---
card: YAL-42
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/ofertas-pro-servidor-firma-y-campanas
toca: Yala/App/Views/Settings/SubscriptionView.swift, Yala/App/Views/Subscription/ProPurchaseComponents.swift, Yala/App/Views/Subscription/PaywallRedisenoVisual/PaywallRedisenoVisualViews.swift, Yala/App/Views/Subscription/OfertasPro/, Yala/App/Logic/OfertasPro/, Yala/App/Views/Shared/ProUpgradeBanner.swift, Yala/App/Views/Panel/PanelView.swift, Yala/App/Services/StoreKitManager.swift, Yala/Services/CloudSync/CloudRemoteConfig.swift, Yala/Configuration.storekit, YalaTests/OfertasPro/, tickets/done/2026-12-27-ofertas-pro-banda-y-codigo.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/ofertas-pro-servidor-firma-y-campanas`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-ofertas-pro-servidor-firma-y-campanas` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

Segunda pieza de las ofertas y campañas de Yala Pro (YAL-42). Jürgen eligió B (t2581u-6): banda con fecha límite; el enlace «¿Tienes un código?» bajo «Restaurar compras»; y para quien nunca tuvo Pro, solo el mes gratis de hoy.
- Propuesta: `tickets/done/maquetas-ofertas-campanas-pro.md` (PR #1720). Artifact: https://claude.ai/artifact/NapuXP6iTpzp6hs5Qymvjy. La maqueta (parche y capturas) está en la Max, en `~/Claude/entregas/2026-12-25-maquetas-ofertas-campanas-pro/`. Si corres en la otra máquina, léela por `ssh max` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.
- En B, la banda va arriba de la página de Pro y el aviso usa el de Pro que ya existe en el Panel (`ProUpgradeBanner`). Sin cuenta atrás: se dice la fecha.
- El enlace del código es el de la propuesta A de la maqueta (bajo «Restaurar compras»), no la fila propia de B.
- Contrato del servidor: `docs/propuestas/ofertas-pro-revenuecat/contrato-servidor.md`.
- Se construye sobre «Volver a Pro» (`ProHistory`, `TrialOfferDecision`).

## Qué se pide

1. Lee las campañas de la configuración remota y decide qué oferta le toca a cada persona según su historial de Pro. Sin campaña vigente, la app se ve exactamente como hoy.
2. Banda con fecha límite arriba de la página de Pro y aviso en el `ProUpgradeBanner` del Panel, respetando el tope de frecuencia por persona.
3. Quien nunca tuvo Pro ve solo el mes gratis de hoy: sin banda ni aviso de campaña.
4. Quien ya estuvo: el título y el botón siguen siendo «Vuelve a Yala Pro» y «Volver a Pro»; la oferta solo cambia el precio. Usa la oferta de recuperación si Apple la da o la promocional firmada por el gateway.
5. Pro hoy con plan mensual: puede ver una oferta para pasar al anual. Al anual no se le ofrece nada.
6. «¿Tienes un código?» como enlace bajo «Restaurar compras», que abre la hoja de canje de Apple.
7. Frena la hoja de recuperación que Apple muestra sola para que no salga junto a «Vuelve a Yala Pro».
8. Agrega ofertas de prueba a `Yala/Configuration.storekit` y comprueba en el entorno de pruebas local lo que la maqueta dejó sin comprobar. Si algo de Apple no se comporta como se esperaba, anótalo.
9. Pruebas en `YalaTests/OfertasPro/`. Capturas por persona en SE y grande, claro, oscuro y letra grande. Nota en `tickets/done/2026-12-27-ofertas-pro-banda-y-codigo.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies precios, productos ni planes actuales, la compra normal ni la prueba gratis.
- No configures App Store Connect ni despliegues nada.
- No uses RevenueCat.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Sin campaña, la página de Pro es la de hoy más el enlace del código.
- Con una campaña de prueba, la banda y el aviso salen para quien corresponde y no para quien nunca tuvo Pro.
- Pruebas de `YalaTests/OfertasPro/` en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

---

## Paso 0

*Decisiones tomadas antes de escribir código (2026-12-28, nocturno).*

- **¿Sigue vigente?** Sí: en `origin/2.4` (79fc808d4) la app no lee `pro.campaigns`, no hay enlace de código y nadie escucha `StoreKit.Message`. El servidor ya está (#1735).
- **¿Qué oferta se aplica?** Con campaña vigente, a quien vuelve: la de recuperación si Apple dice que le toca para ese plan; si no, la promocional firmada. Sin campaña no se enseña ninguna, tampoco la de recuperación.
- **¿Quién es «ya estuvo»?** Quien hoy ve «Vuelve a Yala Pro» y tiene una compra de Pro en este Apple ID: sin transacción no hay nada que firmar. Reembolsado o Pro solo de la cuenta de Yala: sin oferta.
- **¿Y «Pro hoy»?** Solo plan mensual pagado que no vaya a renovar ya al anual. En la prueba gratis no se ofrece: pasar al anual la cortaría y cobraría ese día.
- **¿Cuándo se cobra el paso al anual?** Hoy. Leído en App Store Connect (solo lectura): el anual es nivel 1 y el mensual nivel 2, así que es una mejora inmediata. La frase de la maqueta («Hoy no pagas nada…») no se usa y `Configuration.storekit` copia esos niveles.
- **¿Qué cuenta para el tope?** El aviso del Panel, una vez por día y arranque. La banda de la página se ve siempre.
- **¿Y si la firma falla?** No se compra a precio normal sin avisar: se dice que no se cobró nada; si la campaña terminó, la banda se va.
- **¿Dónde va el enlace del código?** Solo en la página de Pro, bajo «Restaurar compras».
- **¿La hoja de Apple?** Se frena siempre la de recuperación; las demás (cobro fallido, subida de precio) se siguen enseñando.
- **Fuera del `toca:`** Dos conteos de `YalaTests/CloudSync` si el cliente nuevo los mueve, los textos (`Yala/Resources`) y el fragmento de `qa/coverage`.
