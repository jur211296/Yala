---
id: removed-self-cleanup-only-if-no-active-row
status: done
priority: low
area: groups
created: 2026-12-03
updated: 2026-12-20
source: residual del cierre de joiner-flag-residuals-cosmetic-and-service-guard (lote L08 de 2.3.1)
---

# Si te expulsan de un grupo y vuelves a entrar, el arranque decide con la fila equivocada

## El síntoma, en lenguaje de usuario

Me expulsan de un grupo y, antes de abrir la app otra vez, vuelvo a unirme. Con dos filas mías en ese
grupo (la expulsada y la nueva), el arranque mira solo si hay una fila mía expulsada. Hoy, en el peor
caso, no limpia el grupo de quien sí está fuera. Si se alinea mal, puede **borrar el grupo con sus
gastos** al que la persona acaba de volver.

## Qué hay que hacer (decisión de Jürgen del 2026-09-06, sin implementar)

**Manda la fila activa: no se borra nada.** El limpiado de «me expulsaron» de `AppBootstrapper`
(bloque «Removed-self» de `Yala/App/AppBootstrapper.swift`) corre **solo si ninguna fila mía en esa
zona está `active`**. Se contesta con `GroupExpenseService.resolveAllCurrentUserMembers` (la variante
plural) y se fija por test el caso de las dos filas en las dos direcciones:

- canónica `active` + gemela `removed` ⇒ no se borra nada;
- canónica `removed` + gemela `active` ⇒ no se borra nada;
- todas mis filas `removed` ⇒ corre el limpiado.

Al cambiarlo, se retira la entrada de `AppBootstrapper` del allowlist de
`GroupJoinerIdentityConsumerTests` y se reescriben los dos comentarios que remiten aquí.

## Por qué no entró en el lote L08

El lote alineó los cinco consumidores de «(tú)» y la red `cannotRemoveSelf`
(`tickets/done/joiner-flag-residuals-cosmetic-and-service-guard.md`). Este bloque borra datos y
emite tombstones al backend, y quedaba fuera del `toca` del lote. Pide su propio PR, con revisión de la
checklist de nube.

## Cierre (2026-12-20, lote nocturno, card YAL-119)

Hecho como decidió Jürgen. `AppBootstrapper.removedSelfCleanupZones` elige las zonas: lee las filas expulsadas de
cualquier miembro, y por zona resuelve TODAS mis filas con `GroupExpenseService.resolveAllCurrentUserMembers`. Corre el
limpiado solo si alguna mía está expulsada y ninguna activa (`RemovedSelfCleanupDecision`). Se retiró la excepción del
allowlist de `GroupJoinerIdentityConsumerTests`, y el comentario de `AppBootstrapper` ya no remite aquí.

Lo fija `YalaTests/LoteNocturno20261220/RemovedSelfCleanupTests`: los tres casos del ticket, una zona ajena y otra donde
la expulsada es otra persona. Incluye el caso de la gemela del re-join con el flag apagado (la reconoce la resolución
plural, no el flag). Probado con mutantes: quitar «ninguna activa» o volver al flag a secas lo pone en rojo.

**Cambio de alcance, a sabiendas:** antes solo miraba filas con `isCurrentUser` encendido. Ahora una fila mía expulsada
que solo reconoce el `sub` del canal backend también limpia el grupo en el arranque, si no queda otra fila mía activa.
Es lo que el limpiado buscaba: el ticket llamaba «molesto» al grupo que se quedaba sin limpiar.
