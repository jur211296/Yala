---
id: barrido-final-2-4
status: done
priority: high
area: release
created: 2026-12-23
updated: 2026-12-23
card: YAL-734
source: encargo 2026-12-23-barrido-final-2-4 (tercera de cuatro del cierre de 2.4; la siguiente es YAL-735)
---
# Barrido final de 2.4 antes del cierre y TestFlight

**La subida puede seguir: sí, porque el barrido no encontró nada grave en la app** y no hay campos de iCloud ni modelos nuevos
que desplegar. Antes de archivar tienen que entrar los PR abiertos y aplicarse el arreglo de #1685 con #1693 (abajo, H1).

Sesión nocturna en la Max, de 21:40 a 23:20 (Lima). Artifact visual, privado:
https://claude.ai/artifact/N3jYoMjewSw97Q5Ffxk8V6. Capturas en `~/Claude/entregas/2026-12-23-barrido-final-2-4/evidencia/` (Max).

## Qué código se midió

- **Árbol `7de052a99`** (huella de `git write-tree`), una integración local que no se commiteó ni se subió: `origin/2.4` en
  **`943846f0d`** más los 17 PR abiertos a las 21:40. `2.4` a secas no traía casi nada de lo que había que barrer.
- **Al cerrar** entraron #1664, #1676 y #1694 (documentos): `origin/2.4` en `6f116b92d`.
- **#1685 y #1689 cambiaron de punta después de medir** (`96fb54099` y `69fffb691`): el destrabe diario resolvió ahí sus choques.
  Comparada con la mía, su resolución solo cambia un comentario y el orden de un `case`.
- Publicada: **2.3.1**. Última de TestFlight: **2.4 (7)** (`asc`).

## Para la sesión de cierre (YAL-735)

**1 · #1685 y #1693 se rompen entre sí y Git no lo marca.** Cada uno pasa su CI. Juntos, caen tres pruebas de
`LecturaFallidaEnEstadisticasTests`: #1693 lee las ventas dos veces y la prueba de #1685 espera un solo fallo anotado. Las cifras
salen bien. **El segundo que entre deja `2.4` en rojo para los demás.** Arreglo probado sobre la integración: 298 de 298 en las
suites de dinero. En `GroupBridgeStatsAdjustment.build(from:context:)` y `PrestamosEnEstadisticas`:

```swift
// PrestamosEnEstadisticas
static func filas(de transactions: [TransactionItem], context: ModelContext) -> Set<PersistentIdentifier> {
    filasYVentas(de: transactions, context: context).todas
}

/// Lo mismo que `filas`, con las de las ventas también aparte. Las ventas se leen una sola vez: si la lectura falla,
/// el fallo se anota una vez.
static func filasYVentas(de transactions: [TransactionItem], context: ModelContext)
    -> (todas: Set<PersistentIdentifier>, ventas: Set<PersistentIdentifier>) {
    let ventas = filasDeVentasQueDevuelven(de: transactions, context: context)
    return (filasDePrestamos(de: transactions, context: context).union(ventas), ventas)
}

// GroupBridgeStatsAdjustment.build
let sinIngresoNiGasto = PrestamosEnEstadisticas.filasYVentas(de: transactions, context: context)
//   personLoanLegIDs: sinIngresoNiGasto.todas,
//   saleRepaymentIDs: sinIngresoNiGasto.ventas,
```

El parche está en `~/Claude/entregas/2026-12-23-barrido-final-2-4/arreglo-1685-con-1693.patch` (Max).

**2 · #1692 choca con #1682 y #1689 solo en `docs/DECISIONS.md`:** se quedan las dos entradas. No hay más choques por pares
entre los 15 abiertos (`git merge-tree`, 23:10).

**3 · Volver a correr la suite unitaria** cuando todo esté dentro: lo de aquí se midió sobre una integración, no sobre `2.4`.

## PR que siguen abiertos (23:10)

Todos con auto-merge y sin conflicto con `2.4`. **Ningún rojo es de una prueba:** GitHub no dio máquina macOS y canceló los trabajos.

| PR | Qué es | CI |
|---|---|---|
| #1653 | Ayuda de widgets, × en «Presupuestos para ti», logos | Faltan 2 tandas |
| #1671 | El correo del banco se cruza con gastos de grupo | Cayó sin máquina; relanzado |
| #1678 | Unir dos gastos limpia tarjetas y avisos | Falta 1 tanda |
| #1679 | Mascota 1/4: Bandeja vacía, conciliar, último mes | Faltan 2 tandas; va dentro de #1680, #1682 y #1689 |
| #1680 | «¿Son el mismo gasto?» | Cayó sin máquina; va dentro de #1682 y #1689, no se relanza |
| #1681 | Mascota 2/4: asistentes y chat | Cayó sin máquina; relanzado |
| #1682 | Compras en cuotas en la conciliación | Falta 1 tanda; relanzado; va dentro de #1689 |
| #1683 | Mascota 3/4: voz, foto, aviso del banco | En cola |
| #1685 | Dinero 2: grupos, ventas, tarjetas, Panel | Faltan 2 tandas |
| #1688 | La nocturna vuelve a probar la interfaz | Faltan 2 tandas |
| #1689 | Lote chico de conciliación y Bandeja | Faltan 3 tandas |
| #1690 | Lote de pruebas y repo | Faltan 3 tandas |
| #1691 | El relanzado automático, hasta 6 veces | Falta 1 tanda |
| #1692 | Mascota 4/4: cuenta, iCloud, nube, divisa, invitación | En cola |
| #1693 | Dinero 3: repartos sin conexión, web, widgets, Flujo | En cola |

#1695 (documentos de la tienda de OpenAI) también está abierto, sin auto-merge. No es de la app.

## Mergeado desde la build 7

Primera línea de `98205d314..6f116b92d`, más los que entraron dentro de otros.

| Área | PR |
|---|---|
| Conciliación | #1673 (lectura de PDF), #1675 (banco de lectura, sin cambio de modelo) |
| Dinero | #1684 (devoluciones), #1664 (montos imposibles), #1648 (préstamos en el Flujo), #1666 (ojo en Compartido, «≈» del aviso, préstamos futuros), #1651 (Estadísticas por tramos y gasto de grupo repetido), #1650 (boleta, deuda y préstamos) |
| Mascota y «+» | #1654, #1655, #1661, #1674, #1672 (maquetas) |
| Widgets | #1656 (propuesta), #1657, #1658, #1659, #1660, #1662, #1663, #1665 |
| Bandeja y tarjetas en vivo | #1649 (etiqueta «Yala web»), #1676 (iPhone bloqueado), #1646 (servidor) |
| Web y conectores | #1645, #1647, #1686 |
| Pruebas, repo y documentos | #1641, #1642, #1644, #1652, #1667, #1668, #1669, #1670, #1677, #1694 |

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | La suite entera, una vez (17 Pro) | **20.454 pruebas en 2.626 suites: 20.451 en verde, 3 rojas** (H1) |
| Interfaz | 50 pruebas de lo nuevo y 16 de regresión | **66 de 66 en verde**; 29,5 min, el tope |
| Web y gateway | `typecheck` y `npm test` | 1.984 y 1.501 en verde; 94 del gateway saltadas, como siempre |
| Conciliación con IA | A mano en el SE (es claro; es oscuro XXL) y `ConciliadorMismoGastoUITests` | Bien. Las cifras, sumadas a mano, cuadran: la diferencia final es el taxi en efectivo (25,00) |
| Conciliación con cuotas | A mano en el SE (es claro, en oscuro) y `ConciliacionCuotasUITests` | Bien. La deuda cuadra en 4.901,81 |
| Lote chico | Signos en pt-BR XXL (SE), último mes sin tiempo, Bandeja vacía en es, en y pt-BR XXL | Bien. H2 |
| Correo y gasto de grupo | `CruceCorreoGastoGrupoUITests` (3) | Bien |
| Mascota | Voz (en), foto (es), asistentes, Salud (pt-BR XXL); las esperas de cuenta, iCloud, nube, divisa e invitación, fotografiadas montando la vista | Bien |
| Dinero y grupos | Flujo de caja con préstamos: 11.439,28, sumado a mano; Compartido en pt-BR XXL; ojo; boleta con letra grande | Bien |
| Bienvenida y Primeros pasos | `Bienvenida23AltaUITests` (8), `Bienvenida23FinalUITests` (8) | Bien |
| Regresión | Panel, Registros, Estadísticas, Planificación, Ajustes, Integraciones, Importar, Exportar, volver del fondo; `GroupsSmokeUITests` (10), `Cuotas24UITests` (4), `Metas24UITests` (2), `CambioDeDivisa24UITests` (3) | Bien |
| Textos | Paridad de claves y formatos en 16 idiomas | Completa en los `.strings` |

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Card |
|---|---|---|---|---|---|
| H1 | #1685 con #1693 dejan tres pruebas en rojo | media, de proceso | no, con su arreglo | aún no está en `2.4`; ni 2.3.1 ni la build 7 lo tienen | YAL-735 |
| H2 | «1 coinciden»; «Registrar 1» con nada marcado; el título del ciclo se corta en el SE; con XXL el panel de abajo deja poca lista; «Leyendo 3 páginas» con el paso hecho; «Gastos» por «Despesas» en portugués | baja | no | los dos primeros, el título y el texto de «Leyendo», de la build 7; «Gastos», de #1655; el panel no se comparó | [YAL-747](https://linear.app/yala-pe/issue/YAL-747) |

Ninguno es grave, así que la lección fija (medir contra 2.3.1 y la build 7) solo pidió fechar cada uno en el código.

## Despliegues que esperan (Dan)

- **Gateway, tras #1689:** `statement.match`, las cuotas y la lectura por texto (#1673). Hasta entonces la conciliación sigue sin IA
  para emparejar, solo con las reglas del teléfono, y la lectura por texto no funciona en producción.
- **Web:** #1684 y #1693. Hasta entonces, editar una devolución en la web la guarda como gasto.

## Tanda para Jürgen

La de la build 7 sigue igual (`barrido-qa-2-4-pre-build7.md`): un gasto real por Apple Pay y por correo, ahora también con el
iPhone bloqueado (YAL-714, `liveactivity-app-sin-attest-bloqueado`: debe quedar una sola tarjeta). **Visto bueno pendiente:** YAL-678 (`build7-lote2-mascota-separada-y-yala-ia-ordenada`), la mascota separada del «+»;
YAL-637 y YAL-639, pedidos antes. Ninguna card de QA cambió de estado en este barrido.

## Lo que no se probó

- La lectura real de un PDF y el emparejado con IA contra el servidor.
- Dos dispositivos, Apple Pay real e iPhone 14. No se instaló nada en él.
- El gesto final de la Gota al conciliar no se vio en captura; lo fija `LoteChicoConciliacionBandejaTests`.
- La suite de interfaz entera: tope de 30 min.

## Datos y simuladores

Datos `PRUEBA-…` en cuentas reales: ninguno creado, ninguno borrado; todo fueron semillas del simulador. El Pro Max temporal, eliminado;
el 17 Pro y el SE, apagados y borrados de contenido. DerivedData de la sesión, borrado.
