---
id: 2026-12-15-lote-l25-unitarias-lentas-y-nocturna
status: done
priority: medium
area: "ci, tests"
created: 2026-12-15
updated: 2026-12-16
card: YAL-113
source: "Encargo del 15-dic-2026 (lote L25 parte 1: YAL-101, YAL-99, YAL-94, YAL-96, YAL-100, YAL-98, YAL-97, YAL-95, YAL-36)"
---

# Lote L25 · parte 1: pruebas unitarias lentas y la nocturna sin simulador válido

Ocho pruebas unitarias que tardan de 16 a 120 s en el CI y la nocturna que se quedaba sin simulador para la interfaz.
La parte 2 (YAL-39, el CI que recompila todas las unitarias) va en su propia sesión.

## Cierre (2026-12-16)

Nada cambia para quien usa la app: solo pruebas. Medido en la Max (Xcode 27.3, iOS 27.2), mediana de 3 corridas.

| Card | Prueba | Antes | Después | Mutante que la pone en rojo |
|---|---|---|---|---|
| YAL-94 | `everyMetricsCanaryHasAnEmitter` | 31,6 s | 0,39 s | comentar el único emisor de `cloudkitExportFailed` |
| YAL-99 | `everyGroupsSyncBreadcrumbHasACaller` | 8,8 s | 0,06 s | quitar la única llamada de `groupsAttestTerminal` |
| YAL-96 | `everyProductionConstruction_passesAnAttestProvider` | 28,1 s | 0,29 s | `GroupsMembershipClient()` en `GroupFormView` |
| YAL-97 | `productionConstructions_injectTheLiveProvider_neverAnExplicitNil` | 28,3 s | 0,20 s | `attestProvider: { nil }` en `GroupService` |
| YAL-98 | `personalChannelConstructions_passTheSessionRenewalWitness` | 12,0 s | 0,10 s | `SyncPushClient` sin `canRenewSession` |
| YAL-100 | `noLocalizedString_promisesDataNeverLeavesTheDevice` | 7,6 s | 0,46 s | frases prohibidas en `pl` y en `fr` (con mayúsculas) |
| YAL-95 | `thousandsOfRecords_captureAndUndoStayCheap` | 17,0 s | 1,87 s | guardar o buscar por registro, trabajo doble al deshacer, borrado cuadrático |
| YAL-101 | `groupsOnly_debt_legacy_debtAndLegacyButNoFrozen` | 0,001 s | sin tocar | esconder la línea del rastro antiguo |

- **YAL-101 no se reproduce**: los 86 s del 21-nov fueron el runner congelado (la prueba de antes también dejó de escribir
  ~1 min); en las nocturnas del 13 al 15-dic tarda 0,001 s.
- **YAL-36 no se reproduce y `qa.yml` no se toca**: 39 nocturnas desde el 14-nov, ninguna tanda con registro legible usó la imagen 20261112; las
  20261119, 20261123 y 20261207 ven iOS 27.0 con el Xcode 27.1 del CI. `ci-simulador.sh` ya elige entre lo que la imagen
  trae, lo valida con `xcodebuild` y falla con el motivo (22/22 casos de su banco, con el de la 20261112).
- Ampliación fuera del `toca`: una regla en `.claude/rules/testing.md` sobre cómo escribir un source-scan barato.

Capturas: no hay, el cambio no se ve. Registros de las corridas: `~/Claude/entregas/2026-12-16-lote-l25-unitarias-lentas-y-nocturna/logs/`.

### Decidido sin consultar

- YAL-95 con 600 registros reales y 3.000 identificadores sueltos. Su techo de «deshacer el borrado» pasa a ser relativo: el de
  1 s no veía el defecto cuadrático (0,35 s en la Max).
- Se midió en la Max y no en la Mini, ocupada por otra sesión de Yala.

### Queda fuera

- Si una imagen futura vuelve a esconder iOS 27.0, la interfaz de esa noche no corre y lo dice. La salida es subir el Xcode
  del CI, que cambia el compilador de los unit que frenan el merge: decisión aparte.
- `qa/ci-unit-tiempos.json` pesa estas suites con el tiempo viejo; se regenera con tres corridas ya mergeadas (parte 2, YAL-39).
