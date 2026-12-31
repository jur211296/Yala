---
id: 2026-12-30-devoluciones-e-nube
status: done
priority: high
area: "sync, transactions"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 1, primera mitad, de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Guardar en la nube la unión entre gastos y devoluciones

Sesión 2 de 15 de la cadena de devoluciones (YAL-919). La persona aún no ve nada: es el sitio donde se guarda qué
devoluciones son de qué gasto, para que el iPhone, la web y el conector den la misma cifra.

## Contrato para las siguientes sesiones

| Dónde | Nombre | Tipo |
|---|---|---|
| Supabase | `tx_items.refund_bag_id` | `text`, opcional, sin CHECK, sin índice |
| Manifiesto de sincronización | `tx_items.refund_bag_id` | `utf8`, `safe` (va suelta), `since: 20` |
| Swift | `TransactionItem.refundBagID` | `String?`, como `transferPairID` |

- El gasto y todas sus devoluciones llevan el mismo valor, un UUID en texto. Se compara tal cual: no se cambian mayúsculas.
- `null` es «sin unión». Quitar una devolución manda `null` explícito.
- Versión de sincronización: **20**. Con un servidor v19 la app apunta el cambio y lo sube al llegar la v20 (molde de
  `installment_prepaid_count` en `SyncCapability`).
- **`devoluciones-e-modelo-iphone`** sube `SyncCapability.clientManifestVersion` a 20 y quita la columna de
  `ManifestAheadOfThisBuild` (`YalaTests/CloudSync/EntityEmissionParityTests.swift`). Una prueba falla si se olvida.
- **`devoluciones-e-web-sql`:** la web lee la columna y no la escribe directo; necesita su función.

## Resolución

Terminado el 2026-12-31. SQL con marcha atrás, manifiesto v20 y pruebas. El gateway no necesitó código: todo sale del
manifiesto.

- En una base local temporal el SQL se aplica dos veces, se revierte y se vuelve a aplicar. Con uniones guardadas, la marcha
  atrás se niega. No cambia ningún otro permiso.
- Una app v19 y una v20 sincronizan la misma cuenta por las rutas del gateway: a cada una le cuadra su verificación, y
  editar el nombre y el importe desde la v19 conserva la unión.
- El `apply_delta` de las pruebas es de imitación: el de Supabase no vive en el repo.

**Falta desplegar (Dan):** el SQL y después el gateway. Pasos en `docs/RUNBOOK-staging-ddl.md`, «devoluciones_2_4».
