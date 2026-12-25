---
id: barrido-2-4-tras-los-tres-lotes
status: done
priority: high
area: release
created: 2026-12-24
updated: 2026-12-24
card: YAL-765
source: encargo 2026-12-24-barrido-2-4-tras-los-tres-lotes (cuarta de cinco; la siguiente cierra 2.4 y sube a TestFlight)
---
# Barrido de 2.4 después de los tres lotes, antes de la nueva subida

**La subida puede seguir: sí, porque el barrido no encontró nada grave** y no hay campos de iCloud ni modelos nuevos que desplegar.
Antes de archivar tiene que entrar #1709, que trae código de la app, y conviene desplegar Yala web y el conector de IA (abajo).

Sesión nocturna en la Max, de 22:30 a 23:30 (Lima). Artifact visual: https://claude.ai/artifact/H7F8dgchaTBoanseauyMEt. Capturas en
`~/Claude/entregas/2026-12-24-barrido-2-4-tras-los-tres-lotes/evidencia/` (Max).

## Qué código se midió

- **`origin/2.4` en `97c9d862f` más #1706 (`16533888d`), #1708 (`6e134e92c`) y #1709 (`36fc25b14`)**, sumados en local sin choques.
  Árbol `cf0a3d0a9`; no se subió. Los tres lotes seguían abiertos al empezar y son lo que había que barrer.
- #1706 entró durante el barrido (`06dd6d618`), y `2.4` quedó idéntica a esa parte de la suma. Si #1708 y #1709 entran con esas
  puntas, el código de la app será el medido y no hace falta repetir la suite.
- Publicada: **2.3.1**. Última de TestFlight: **2.4 (8)**, de `43f2da0e3` (`asc`).

## PR desde la build 8

`git log --first-parent 43f2da0e3..origin/2.4`:

| PR | Qué es |
|---|---|
| #1699 | Saldo inicial de una tarjeta en cuotas con dos teléfonos sin conexión |
| #1700 | Comprobación corta por zona y `SECURITY.md` (sin cambio en la app) |
| #1701 | Conciliación y Bandeja: interés junto, cuotas en la Bandeja, cobros idénticos, «≈» al crear un presupuesto |
| #1702 | Cierre completo de la tarjeta del correo y base de los canales (servidor) |
| #1703 | Abrir y cerrar la tarjeta del correo por canal, **apagado** (servidor) |
| #1704 | Un PR pide dos Mac y le basta uno (CI) |
| #1705 | Un solo aviso si el correo llega antes que Apple Pay (app y servidor) |
| #1706 | Pagos de grupo unidos a un cargo, repartos editados a la vez y saldo inicial con dos teléfonos |
| #1707 | Destrabe diario del 24-dic (documentos) |

**Siguen abiertos** (23:30):

| PR | Qué es | Estado |
|---|---|---|
| #1709 | Seis detalles de conciliación y Bandeja, cuotas desde la web, último segundo del día | Auto-merge. Un trabajo cayó sin máquina y el otro, que basta, sigue en cola. **Tiene que entrar antes de archivar** |
| #1708 | Nocturna con 22 tandas y un solo aviso (CI) | Auto-merge. Cayó sin máquina y se relanzó solo (intento 2). No cambia la app |
| #1695 | Material de la tienda de OpenAI | Borrador, solo documentos |

**Ningún rojo es de una prueba:** en los dos, GitHub no dio Mac («not acquired», 0 pasos) y no se probó nada.

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | La suite entera, una vez (17 Pro) | **20.571 en 2.641 suites, ninguna roja**; 41 saltadas |
| Interfaz | 38 de lo nuevo y grupos, y 20 de cuotas, importar, tarjetas en vivo, metas y asistente de presupuesto | **58 de 58**; 27,5 min de 30 |
| Web, gateway y conector | Tipos, `npm test` y `verify/servidor.sh` (también el sitio) | 1.995, 1.569 y 390 en verde; 94 del gateway saltadas, como siempre; los cuatro arrancan |
| Versión de tienda | Esquema `Yala` en Release, para simulador | Compila. Falta el archivado, que es de la sesión siguiente |
| Cuotas por la Bandeja | A mano, SE, inglés oscuro: conciliar → Bandeja → guardar en lote | La fila dice «12 installments» y la Visa queda en 4.901,81, lo que dice el banco |
| Detalles de conciliación | A mano: SE en español claro y en portugués oscuro XXL; Pro Max en inglés. Aviso de categorías, en el 17 Pro | Ciclo entero, «Registrar» apagado sin nada marcado, «1 coincide», «Leí 2 de 3 páginas», «Despesas anotadas» |
| Pagos de grupo unidos, repartos a la vez, saldo inicial, último segundo del día | `PagoUnidoAUnCargoTests`, `RepartosEditadosALaVezTests`, `SaldoInicialDosTelefonosTests`, `UltimoSegundoDelDiaTests`; interfaz de saldo inicial, Bandeja y grupos | Bien. Leí además a mano el código que quita partes de un gasto: solo actúa si las de la última edición suman el gasto |
| Tarjetas en vivo | A mano, SE bloqueado: la del correo (de muestra) y la de Apple Pay | La de Apple Pay se retira sola (vida acortada a 25 s) |
| Regresión | Entrada, Panel, Registros, Estadísticas, Presupuestos, Planificación, Ajustes, Grupos, Bandeja, importar, exportar y volver del fondo, en SE y Pro Max, claro y oscuro, tres idiomas y XXL | Bien. H1 |

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Card |
|---|---|---|---|---|---|
| H1 | Al abrir, la mascota flotante queda encima de contenido: la nota de salud en el Panel y un importe en Registros (SE), un texto en Compartido (SE, XXL) y el botón «Ver grupos» (Pro Max, XXL). Al desplazar se ve todo | baja | no | #1654: está en las builds 7 y 8, no en 2.3.1 | [YAL-771](https://linear.app/yala-pe/issue/YAL-771) |
| H2 | Un pago planificado de monto variable sale «-≈ S/ 90.00», y el total «Te falta pagar» que lo suma va sin «≈» | baja | no | Las dos cosas ya están en 2.3.1 | Sin card: no es de 2.4 |

## Para la sesión de cierre

1. Esperar #1709; si cambia de punta, repetir al menos sus pruebas.
2. **Dan, antes de la build:** Yala web y el conector de IA. Sin ellos, con los datos en la cuenta de Yala, la web y el conector
   enseñan el dato interno de las cuotas en «Lo que llegó» (#1701).
3. **Dan, sin prisa:** `web8_03_editar_gasto_conserva_cuotas.sql`, la migración 0012 del gateway y el gateway, primero en staging.
   Hasta entonces no actúan el aviso único (#1705), el cierre completo de la tarjeta (#1702) ni la edición de repartos desde la web.
   La bandera `LIVEACTIVITY_CORREO_CANAL` se queda apagada hasta su prueba en el iPhone 14.
4. Qué hay desplegado hoy no se midió: esta sesión no tiene acceso a Cloudflare.

## Lo que no se probó

- Dos dispositivos con iCloud real, un pago real por Apple Pay y correo, y Yala web con sesión. El guion del aviso único y el de los
  canales esperan el despliegue: `liveactivity-doble-aviso-correo-antes-que-apple-pay` y `liveactivity-canales-iphone-14`.
- El iPhone 14: lo nuevo que lo necesita depende del despliegue. No se instaló nada en él.
- El aviso de categorías con letra grande en el SE no se pudo montar a mano; lo probó #1709. El «≈» al crear un presupuesto solo se
  comprobó con `PresupuestoAproximadoAlCrearTests`.
- La suite de interfaz entera: tope de 30 min.

## Datos y simuladores

Datos `PRUEBA-…` en cuentas reales: ninguno creado, ninguno borrado; todo fueron semillas del simulador. El Pro Max temporal, eliminado;
el 17 Pro y el SE, apagados y borrados de contenido.
