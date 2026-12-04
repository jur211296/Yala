Yala
# Cambiar el CI de macOS: el push a 2.3 solo compila y la nocturna corre con 4 tandas a la vez
---
toca: .github/workflows/qa.yml,.github/workflows/nocturna-vigilante.yml,docs/ci-macos-propuesta/,tickets/backlog/2026-12-01-ci-macos-push-solo-compila-nocturna-4-tandas.md,tickets/done/2026-12-01-ci-macos-push-solo-compila-nocturna-4-tandas.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/testflight-2-3-build-15
---

Decisión de Jürgen (1-dic, «lo recomendado»): aplicar las opciones 1 y 2 de `docs/ci-macos-propuesta/README.md`. Las dos cuestan 0 USD. Las demás opciones NO se tocan. Este encargo va después de la build 15 para no mover el CI antes de TestFlight.

## Qué se pide
1. **Opción 1**: en el push a 2.3 (el commit del merge), el workflow solo compila y guarda la caché, sin correr las tres tandas de unit. Los PR siguen igual: `tests` sigue siendo lo que frena el merge. Las unit las corre la nocturna esa misma noche.
2. **Opción 2**: la nocturna con `max-parallel: 4` (hoy 3).
3. Verifica con un PR de prueba o con el siguiente PR real que: el push a 2.3 compila y NO corre las tandas, un PR sigue corriendo todo, y `tests` sigue exigiéndose en los PR. Cita runs reales en el cierre. Si algo no se puede verificar antes de mergear, dilo con el motivo.
4. Anota en el README de la propuesta qué opciones se aplicaron y la fecha. Mide una semana después el consumo de macOS y la cola, y deja una card de seguimiento para esa medición (no la hagas ahora).
5. La card «Elegir qué hacer con el CI de macOS: sí, no o después por opción» (de Jürgen): coméntala con lo aplicado y ciérrala. Todo ticket nuevo tiene su card.

## Qué NO hay que tocar
- Solo lo de `toca:`. No cambies los ajustes del repo ni de las reglas de protección, ni el runner. Los `.ckdb` sin commitear de Jürgen no se tocan. Sin firma de IA en commits ni en el PR. Si necesitas otro archivo, pídelo con una consulta y déjalo en «Decidido sin consultar».

## Cómo se sabe que está bien
- Un PR contra 2.3 en auto-merge, con los workflows validados, y los runs citados.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con motivo o «Nada». Todo en español neutro latinoamericano.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

- **Qué es «push a 2.3»**: el push a la rama POR DEFECTO del repo (`github.event.repository.default_branch`, hoy 2.3), no un literal. Se muda solo con la rama por defecto. El push a `1.0` (hotfix publicado) sigue corriendo todo: no lo pide el encargo y ahí no hay nocturna.
- **Dónde se decide**: una salida nueva `solo_compila` del job `changes`. Falla cerrado: vacía = corren las tandas.
- **`tests` en el push**: sigue corriendo, con el veredicto del build (verde si compiló, rojo si no). No se toca `ci-unit-resultado.sh` (fuera de `toca:`): un paso en línea en `qa.yml`.
- **Aviso a Grok**: se salta en el push que compiló en verde; si el build cae, avisa como antes («la suite no llegó a correr»).
- **Reglas `.claude/rules/ci-qa.md`**: quedan desactualizadas en dos frases, pero están fuera de `toca:`. No se tocan; va en «Encontrado».
- **Verificación**: el PR propio verifica «un PR corre todo» y `tests` requerido. El push a 2.3 solo se ve tras el merge: se cita el run si llega dentro de la espera, si no queda en la card de seguimiento.
