---
id: barrido-qa-2-4-pre-build7
status: done
priority: high
area: release
created: 2026-12-21
updated: 2026-12-21
card: YAL-663
source: encargo 2026-12-21-barrido-qa-2-4-pre-build7 (paso 1 de 2; el 2 es la subida, YAL-664)
---
# Barrido QA de 2.4 antes de la build 7

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 16 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-21 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

**La subida puede seguir: sí, porque el barrido no encontró nada grave** y la build 7 no añade campos de iCloud ni
modelos guardados que desplegar. Antes de archivar conviene que entre #1628 (una sola notificación por gasto), que sigue con el
CI en marcha y el auto-merge puesto. Si #1628 vuelve a rojo por `SaldoPanelConGuardadosSeguidosTests`, es falso (ver «Los rojos»).

Sesión semi en la Max, de 16:20 a 17:30 (Lima). Card YAL-663. Artifact visual, público:
https://claude.ai/artifact/KijZLaLcYf1FNcrhPVJNpf. Capturas en
`~/Claude/entregas/2026-12-21-barrido-qa-2-4-pre-build7/evidencia/` (Max).

## Qué código se barrió

- **Árbol medido: `349ccd934`**, una integración local que no se subió: `origin/2.4` en `b9e964205` más los tres PR
  abiertos, mergeados sin conflicto: #1628 (`76f7fd0bb`), #1638 (`f7053a6fb`) y #1639 (`907d6929c`).
- **Al cerrar**, #1638 y #1639 ya entraron. El código de la app en 2.4 solo se diferencia de lo medido en lo de #1628.
- **No entra en la build 7 si no mergea antes:** #1628, con el CI en marcha a las 17:27. Sin él, un gasto que llega por Apple Pay
  y por correo puede dar dos avisos, como en la build 6.
- Publicada: **2.3.1** (App Store). Última de TestFlight: **2.4 (6)**, del 18-dic (`asc`).

## Los PR desde la build 6

34 en primera línea entre `ef272fe938` (#1600) y `b9e964205`, más los tres de arriba.

| Área | PR |
|---|---|
| Live Activities y notificaciones, app | #1613 (reintentar el permiso de cierre), #1614 (Guardar busca repetidos), #1616 y #1626 (la Bandeja cierra tarjetas, también «Son el mismo»), #1618 (tarjeta gemela), #1625 (Apple Pay completa la del correo), #1629 (cuenta regresiva y tarjeta unida), #1635 (silencio nocturno), #1628 (una sola notificación), #1639 (píldora de la isla) |
| Live Activities, servidor | #1612, #1615, #1623, #1624, #1627, #1630, #1631, #1632, #1634 |
| Live Activities, documentos | #1610 (auditoría), #1633 (canales de iOS 18, medir y preparar) |
| Mascota | #1604, #1605, #1606, #1608 |
| Yala Pro y alta | #1619 («Tu Yala está listo»), #1620 (paywall), #1621 (candados de la web y enlace `/pro`) |
| Dividir boleta | #1617 (propuesta), #1637 (hoja de la línea y reparto), #1638 (imagen con detalle) |
| Lotes y Bandeja | #1603 (gasto compartido repartido), #1607 y #1622 (lotes nocturnos) |
| Conectores | #1609, #1611, #1636 |

## Para la subida

1. **iCloud:** nada que desplegar. Ningún cambio en `Yala/Models`, `.ckdb` ni `.sql` desde #1600, y
   `pendingProductionDeploy` está vacío.
2. **Gateway: no frena la app.** Todo lo del servidor de la tabla, más la mitad de #1628 y #1635, espera su despliegue. Hasta
   entonces la app funciona como en la build 6: el silencio nocturno del correo y la notificación única no se notan.
3. **Web y sitio:** `/pro` y los candados con QR funcionan cuando se desplieguen.

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | La suite entera, una vez (`pruebas-rapidas.sh`, iPhone 17 Pro) | **19.966 casos en 2.553 suites, 19.963 en verde.** 3 rojos conocidos |
| Interfaz | 15 clases de lo nuevo y de regresión, enteras o en parte, en 28 min | **60 pruebas: 59 en verde** (una al repetirla) y 1 rojo falso |
| Web | `npm run typecheck` y `npm test` de `webapp/` | **1.935 en verde**; typecheck limpio |
| Gateway | `npm test` | **1.468 en verde**, 94 saltadas |
| Paywall | iPhone SE claro y en inglés con XXL; 17 Pro Max oscuro; compra fingida; abierto por `yaladev://pro`; `YalaProLote06UITests` (4) | Bien. Elegir el mensual cambia el primer cobro al momento. «Restaurar compras» se ve; no se pulsó |
| «Tu Yala está listo» | SE en español y portugués; `Bienvenida23FinalUITests` (2) | Bien |
| Mascota 1 a 4 | Panel, Estadísticas, Planificación, Compartido, Bandeja y chat; es, en y pt-BR; `MascotaBandejaUITests`, `YalaAILoteDecidido07UITests` | Bien |
| Tarjetas en la pantalla bloqueada | SE: Apple Pay, unida y correo, con las demos | Bien: todo cabe |
| Isla | 17 Pro Max, compacta y abierta (grabada: `simctl screenshot` no la dibuja) | Bien: nada se corta |
| Apple Pay, Bandeja y avisos | `LiveActivities24UITests` (4), `InboxNotificationTapUITests` (4), `InboxCrudUITests` (9) | Bien. El aviso real queda en la tanda |
| Dividir boleta | 13 personas y 60/30/10 por `DividirBoletaHojaLineaUITests`; imagen en los tres diseños; a mano en pt-BR con 7 porciones; en inglés, oscuro y XXL en el SE | Cuadra: 20,57 + 13,71 + 6,86 + 6,86 = 48,00 y 99,32 + 50,46 + 43,61 + 43,61 = 237,00. Hallazgo H2 |
| Gasto unido en la Bandeja | A mano en el SE: une, dice las fuentes y «Separar» lo devuelve a dos | Bien |
| Lotes #1607, #1622 y #1603 | Sus pruebas unitarias, dentro de la suite completa | Bien |
| Regresión | `GroupsSmokeUITests` (10), `Cuotas24UITests` (4), `Metas24UITests` (2), `Importar24UITests` (6), `PanelHeroSaldoUITests`; a mano Planificados, Cuotas, Metas, Ajustes, Importar y volver del fondo | Bien. Exportar, solo por unitarias |

### Los rojos, y por qué no son de la app

- **`VolverAProSandboxTests` (3 casos):** falla dentro de la suite completa y pasa solo (3 de 3). El CI ya lo rescataba el
  18-dic, antes de la build 6. Tiene tres cards repetidas: YAL-603, YAL-604 y YAL-658.
- **`SaldoPanelConGuardadosSeguidosTests` en el CI de #1628:** da 8 s de reloj al Panel. En otros PR pasa en 12 a 15 s de
  prueba total; aquí falló en 17 s, dos corridas seguidas. En la Max, con ese código dentro, pasa en 3,3 s. #1628 no toca el
  Panel. Re-run lanzado dos veces.
- **`BandejaUnirAlLlegarUITests`:** la app abrió la Bienvenida en vez del Panel. Era la primera prueba de la tanda y el
  registro del simulador muestra Yala reinstalándose en ese segundo. Que arrancó sin los argumentos de prueba es
  inferido: el registro no muestra la siembra. A mano, 3 arranques de 3 bien y el recorrido entero también.
- **`DividirBoletaSinGrupoUITests/test_groups_equalSplit_noNewGroup`:** contó 1 grupo antes y 2 después. La semilla trae dos
  y el segundo quedaba fuera de pantalla. Pasó al repetirla.

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Card |
|---|---|---|---|---|---|
| H1 | De noche, el aviso único de Apple Pay y correo suena: el silencio solo cubre la tarjeta del correo. Leído en el código del servidor | baja | no | #1628 con #1635, sin desplegar | [YAL-666](https://linear.app/yala-pe/issue/YAL-666) |
| H2 | Boleta: el pie de Porciones trunca («6.85» cuando tocan 6.86); en inglés «100 %» con espacio y el «%» cae solo en XXL; el botón de repartir queda centrado en XXL | baja | no | #1637, nunca publicado | [YAL-667](https://linear.app/yala-pe/issue/YAL-667) |
| H3 | La prueba del saldo del Panel va al límite en el CI y frena PR ajenos; la de la boleta cuenta grupos que no se ven | de proceso | no | de antes | [YAL-668](https://linear.app/yala-pe/issue/YAL-668) |

El comprobador `guion-tanda-check.py --tablero` dice «0 cards in qa»: no lee Linear, donde hay 17. Las 17 se contrastaron a mano
con `tablero listar` y todas salen en esta nota. Card: YAL-669.

Lección fija de barridos: ningún hallazgo fue grave, así que no hizo falta medir contra 2.3.1 ni contra la build 6.

## Tanda para Jürgen · 2.4 build 7

Nada de esto frena la subida. Unos 15 minutos, **después de desplegar el Gateway a producción**.

### 1 · Un gasto que llega por Apple Pay y por el correo del banco (TestFlight 2.4 (7), iPhone 14)

Por qué se queda: un gasto duplicado sería grave, y el simulador no recibe avisos reales. Cards YAL-561, YAL-646, YAL-649, YAL-654,
YAL-406, YAL-408, YAL-420, YAL-421.

1. De día, con el iPhone bloqueado, paga con Apple Pay algo que también avise por correo. No toques nada.
2. Queda una sola tarjeta. A los 5 minutos llega una sola notificación, con cuenta y categoría, y suena una vez.
3. Repite y toca «Aprobar en Yala». La tarjeta se va, no llega ninguna notificación y en Registros el gasto está una vez.
4. De noche, un gasto que llega solo por el correo no abre tarjeta y su aviso no suena.

### 2 · Lo de siempre

Siguen como en la build 5 (`docs/qa/barrido-2-4-build-5/tanda.md`, puntos 1 a 3).

## Preguntas de visto bueno pendientes para Frank

| Card | Pregunta | Capturas (en la carpeta de evidencia) |
|---|---|---|
| YAL-637 | ¿Te convence la página de Yala Pro con la mascota y «Hoy pagas»? | `se-paywall-claro-1..3`, `pm-paywall-oscuro-1..3` |
| YAL-639 | ¿Te convence «Tu Yala está listo» al cerrar Primeros pasos? | `se-listo-claro-1`, `se-listo-oscuro-pt-1..3` |

## Lo que pasó a done

| Card | Evidencia |
|---|---|
| YAL-655 Hoja de la línea de la boleta | `DividirBoletaHojaLineaUITests` y el recorrido a mano |
| YAL-632 Tarjetas gemelas | `LiveActivityTarjetaGemela`; un fallo no pierde ni duplica datos |
| YAL-631 La Bandeja cierra tarjetas | `LiveActivityBandejaCierre`, `LiveActivityBandejaSonElMismo`, `InboxCrudUITests` |
| YAL-32 Cerrar sesión cierra Yala web | `ConnectedBrowsersSignOutTests`; el cierre del teléfono no depende de la web |

## Lo que se queda

| Card o ticket | Qué lo retiene |
|---|---|
| YAL-561, YAL-646, YAL-649, YAL-654, YAL-406, YAL-408, YAL-420, YAL-421 | Tanda, punto 1: avisos reales y el Gateway sin desplegar |
| YAL-56 Apple Pay en pausa | Un pago real de Apple Pay |
| YAL-637, YAL-639 | Visto bueno visual |
| YAL-453, YAL-441 Mascota | Visto bueno y decisión de diseño, ya pedidos |
| YAL-627 Tienda de ChatGPT, YAL-576 y YAL-37 Yala web | No son de la app |
| YAL-43 Primeros pasos en la cuenta | Decisión de Jürgen |
| `2026-12-10-cuotas-2-4-device-qa`, `2026-12-09-ventas-en-cuotas-2-4`, `groups-settlement-reminder-stale-clock`, `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Como en la build 6: su guion sigue pendiente |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada`, `2026-12-02-fluidez-panel-y-scroll`, `2026-12-03-legal-y-privacidad-2-3-1`, `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla`, `2026-12-04-tirones-registros-y-panel-2-3-1`, `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover`, `insights-small-recurring-spending-card`, `new-record-suggests-previous-descriptions`, `onboarding-sigue-los-estilos-del-resto-de-la-app`, `own-telemetry-panel-by-sections`, `scheduled-payments-show-subscription-logos`, `siri-free-users-on-device-model-awaits-decision` | Tickets de 2.3 o 2.3.1, fuera del alcance como en las builds anteriores |

## iPhone 14 y datos de prueba

- **iPhone 14:** no se usó. Lo nuevo que lo necesita depende del Gateway sin desplegar.
- **Datos `PRUEBA-…` en cuentas reales: ninguno creado, ninguno borrado.** Todo corrió en el simulador con semillas.
- Simuladores apagados. El 17 Pro y el SE, borrados de contenido; el Pro Max temporal, eliminado.

## Saltado o asumido sin preguntar

- **Se midió 2.4 con los tres PR abiertos**, no `origin/2.4` a secas: dos eran dependencias del encargo.
- **La suite de interfaz completa no se corrió:** son más de 400 clases y el tope es de 30 min.
- **Yala web no se vio en pantalla:** el bundle principal de staging no contiene los textos de los candados nuevos, así que se midió por sus
  pruebas, como pedía el encargo.
- **Exportar no se abrió a mano**, y «Restaurar compras» no se pulsó.
- **Dos dispositivos:** no se probó.

## Decidido sin consultar

- Cuatro cards pasaron a done con el filtro de `/barrido-qa` (tabla de arriba).
- Los tres hallazgos van a Backlog y no se arreglan aquí: ninguno frena, y uno es del servidor.
- El rojo de #1628 se clasificó como falso y se relanzó, sin tocar su rama.

## Lección

- La primera prueba de interfaz tras instalar puede arrancar sin sus semillas y culpar a la app: antes de creer el rojo, mirar la
  grabación del `.xcresult` y repetir ese arranque a mano.
- Una prueba con plazo de reloj mide el runner, no la app.
