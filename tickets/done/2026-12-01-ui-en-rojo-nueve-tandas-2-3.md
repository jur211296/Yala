---
id: 2026-12-01-ui-en-rojo-nueve-tandas-2-3
status: done
priority: high
area: "qa, pruebas de interfaz, ci"
created: 2026-12-01
updated: 2026-12-01
---
# Nueve tandas de pruebas de interfaz en rojo en 2.3: arreglarlas o dejarlas en cuarentena con dueño

Card del tablero: «Nueve tandas de pruebas de interfaz en rojo en 2.3: arreglarlas o dejarlas en cuarentena con
dueño». Pedido de Jürgen el 1-dic-2026 a las 9:26 Lima.

## Qué salió rojo

Nocturna de 2.3 del 1-dic-2026 (commit 72980ff, corrida 46564852521). Rojo final tras los reintentos, por tanda:

| Tanda | Prueba | Mensaje |
|---|---|---|
| 3 | `CreditCardStatementUITests/test_cashFlow_showsTheCardPaymentInItsMonth` | Ni este mes ni el siguiente traen el pago |
| 4 | `Finde23ProductoDecididoUITests/test_tendencias_conUnaSemana_esperaYDiceCuantoCambio` | La gráfica de saldo no dice de dónde partió |
| 5 | `CalendarioPagosOpcionAUITests/test_calendar_monthInThreeCapsules_andTheDayListCarriesItsTotal` | Falta la cápsula de vencido |
| 5 | `FlujoLimitesPagosYMonedaUITests/test_montoFijoEnUSD_…` | Cuelgue de 10 min sin reintento |
| 6 | (ninguno: la tanda agotó su tope de 110 min sin `.xcresult`) | Con dos rojos que se reintentaban dentro |
| 7 | `SiriIntentsUITests/test_openAccount_opensItsDetailSheet` | Siri no ve ninguna cuenta |
| 9 | `FlujoNecesariasLote08UITests/test_othersSheet_…` | La hoja de no considerados no enseña nada |
| 10 | `ArchivedAccountKeepsHistoryUITests/test_archivingAnAccount_…` | Failed to determine hittability of profile_avatar |
| 13 | `TextosGrandesRegresionUITests/test_avisoDeEjemplo_enIngles_…` | Leyó «Text In A Viewfinder» |
| 14 | `FlujoCambiarLimiteUITests/test_soloEsteMes_conCero_cambiaSoloEseMes` | El mes en curso no tomó el 0 |

Contra la nocturna del 30-nov (solo el rojo crónico de la tanda 13): casi todo es nuevo, y la corrida fue de las 23:56
del 30-nov a las 9:00 del 1-dic, hora de Lima. Entre las dos nocturnas no entró nada de flujo de caja ni de pagos.

## Causa y arreglo

| Prueba | Causa | Qué se hizo |
|---|---|---|
| Calendario de pagos | La prueba: daba por hecho que siempre hay vencidos; los días 1 y 2 no hay (el primer pago del seed vence el 3) | Afirma la cápsula del día 5 en adelante y su ausencia los días 1 y 2 |
| Tendencias con una semana | La prueba: «Este mes» el día 1 tiene un solo día y la gráfica no tiene de dónde partir | Corre con «Últimos 7 días» |
| Detalle de línea (tanda 6) | La prueba: el día 1 la línea no tiene registros en el mes en curso | Si la lista dice vacío, toca la barra de un mes con registros |
| Hoja «Otros» | La prueba: el día 1 el mes en curso no tiene no considerados | Si sale vacía, compara con dos meses atrás |
| Tarjeta en flujo de caja | La prueba: con el pago en el mes siguiente (30-nov → 11-dic) tocaba la cápsula del mes tras bajar | Calcula el mes del pago y va a él antes de bajar. Cuarentena hasta verla en una nocturna de los días 19 a 31 |
| Cambiar límite | Probable: el toque al centro del campo dejaba el cursor delante; «02,200» se filtra a 2,200 | Toca el borde derecho y comprueba el 0 antes de guardar. Cuarentena |
| Archivar cuenta | La prueba: `isHittable` sobre el avatar sin marco válido falla en vez de devolver falso | Solo lo pregunta con el marco dentro de la ventana. Cuarentena |
| Siri abre la cuenta | Inestable: la foto de cuentas que lee Siri aún no estaba escrita | Relee hasta 15 s (los tres casos de la suite). Cuarentena |
| Textos grandes en inglés | La prueba: leía el ícono de la etiqueta en vez del texto (iOS 27.0 del runner) | Lee el texto. Cuarentena (en iOS 27.2 no se repite) |
| Monto fijo en USD | No se reintentó porque la tanda 5 ya tenía otro rojo (calendario): es la regla de `ci-ui-veredicto.py` | Con el calendario arreglado, el próximo cuelgue se reintenta solo. Sin cuarentena |

Las pruebas de Grupos de la tanda 6 son de otra sesión y no se tocaron.

## Evidencia

Simulador iPhone 17 Pro, iOS 27.2, en la Max, el 1-dic-2026 (día 1, el caso que falló):

- Antes del arreglo: calendario, tendencias, detalle de línea y hoja «Otros» en rojo con el mismo mensaje que la
  nocturna; las otras seis pasan.
- Después: tres vueltas de los 12 casos (los 10 rojos y los dos casos hermanos de Siri), más el gate con las 9 clases
  enteras.
