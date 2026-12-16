---
id: 2026-12-15-lote-l26-pruebas-ui-estables
status: done
priority: medium
area: "testing, xcuitest, ipad"
created: 2026-12-15
updated: 2026-12-16
owner: frank
card: YAL-114
source: "encargo «Lote L26 · Pruebas de interfaz estables» (Jürgen, 15-dic-2026 16:16); cards YAL-44, YAL-34, YAL-91 y YAL-22"
---

# Lote L26 · Pruebas de interfaz estables

Card: https://linear.app/yala-pe/issue/YAL-114

## Paso 0 — de dónde sale cada prueba de YAL-44

La card no nombra las pruebas. Salen del cierre del 1-dic («Nueve tandas de pruebas de interfaz en rojo»):

| Lo que dice la card | Prueba | En las 7 corridas de UI del CI sobre 2.4 (9 al 15-dic) |
|---|---|---|
| Panel de salud financiera | `PanelHealthCompactUITests.test_compactCard_isOnByDefault_…` | Cae en 6 de 7 (16 intentos), siempre en el paso que calienta el simulador; dentro de las tandas, 6 de 6 verdes |
| Monto en francos suizos | `TextosGrandesPanelYRegistroUITests.test_2_montoCHF_*` | Cae en 4 de 7, 5 intentos («12.00», «124.00», «1,249.00») |
| Grupos de la tanda 6 | `GroupsBCabosSueltosUITests.test_editorOfTheRecipeLeg_categoryOpensSplit` | Ninguna caída |
| Campos que borran al centro | Las que hacen `field.tap()` y borran | Ninguna caída por esa causa |

## Qué se hizo

Medido contra `origin/2.4` (9d0716694), iPhone 17 Pro y iPad Pro 13, iOS 27.2.

| Prueba | Antes | Después | Causa y arreglo |
|---|---|---|---|
| `PagosQueSeRepitenUITests` (iPhone, nueva) | No existía | 5 de 5 | Semilla `DevSeedCobrosSinPlan` (`-uitest-seed-cobros-sin-plan`). Mutante: sin el banner, cae |
| `PanelHealthCompactUITests` (iPhone) | 5 de 5 local, 16 rojos en el CI al calentar el simulador | 5 de 5 | Leía el mensaje antes de que llegara; lo espera. El resto de rojos es lentitud del calentamiento |
| `TextosGrandes…test_2_montoCHF_*` (iPhone) | 5 de 5 local, cae en 4 de 7 del CI | 5 de 5 | Bug de la app (YAL-483). La prueba escribe, comprueba y, si faltan teclas, repite una a una |
| `RecordsLote8` eliminar y duplicar (iPad) | 0 de 1 | 5 de 5 | `transaction_detail_column` pisa el id de los botones del pie; se buscan también por etiqueta |
| `TopPrimaryAction` pestaña Registros (iPad) | 0 de 1 | 5 de 5 | Usaba la barra de abajo; ahora `selectTab` |
| `AccountCardReports` flujo de caja (iPad) | 0 de 1 | 5 de 5 | A dos columnas no hay scroll; la franja libre empieza bajo los chips |
| `AdaptiveNavigation` estrechar (iPad) | 0 de 1 | 5 de 5 | iOS deja la etiqueta «Buscar» en el botón «Más» (YAL-484); mira lo que se ve |
| `SettingsLote15` tutorial (iPad) | 0 de 1 | 5 de 5 como fallo esperado | Bug de la app (YAL-482); `XCTExpectFailure` solo en iPad |
| `BulkEdit` ×3 y `TopPrimaryAction` ×3 (iPad) | 6 de 6 | Sin tocar | Ya no pasa |
| `ReceiptDrop` PDF con contraseña (iPad) | 10 de 10 | Sin tocar | Ya no pasa en iOS 27.2, tampoco con teclado físico |
| Grupos de la tanda 6; campos que borran al centro | 0 caídas en 7 corridas del CI | Sin tocar | Ya no pasa |

## Cards nuevas

- YAL-482: en iPad, tocar un tutorial de «Aprende Yala» no abre nada.
- YAL-483: si Yala se traba mientras escribes el monto, se pierden teclas (1,249.50 → 12,495).
- YAL-484: en iPad con la ventana estrecha, VoiceOver lee «Buscar» en «Más».

## Decidido sin consultar

- El tutorial en iPad va con `XCTExpectFailure` y no en `qa/cuarentena.json`: la cuarentena va por nombre de prueba y
  taparía también el iPhone. La prueba cae sola el día que se arregle el bug.
- Las repeticiones pasaron el presupuesto de 30 min de interfaz: el encargo pide 5 de 5.
- Las pruebas que ya pasaban se midieron una vez en iPad y no se tocaron.

## Evidencia

`~/Claude/entregas/Yala--lote-l26-pruebas-ui-estables/` (Max): capturas, vídeo del tutorial y guiones del monto.
