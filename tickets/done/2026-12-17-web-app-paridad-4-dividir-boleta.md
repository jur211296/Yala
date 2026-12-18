---
id: 2026-12-17-web-app-paridad-4-dividir-boleta
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-585
source: encargo 2026-12-18-web-app-paridad-4-dividir-boleta (parte 4 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 4/9: dividir una boleta ítem por ítem, a mano o con foto o voz

«Dividir una boleta» llega a la web por dos entradas. En el detalle de un grupo, junto a «Nuevo gasto», reparte la
boleta entre los miembros y la guarda como gasto del grupo, con la parte exacta de cada uno. En Personas, una tarjeta
arriba de la lista: reparte con quien sea (aunque no use Yala) y registra solo tu parte, como borrador en la Bandeja,
igual que el iPhone. Se empieza con una foto de la boleta, dictándola o escribiendo a mano. La IA lee las líneas, y
la frase o la nota dicen quién comió qué. Después se revisa cada línea (quién la paga, importe, añadir o quitar), se
decide cómo entran la propina, el servicio y los impuestos (fuera, en proporción, a partes iguales o solo para unos), y
se ve cuánto le toca a cada uno, al céntimo.

## Qué quedó

- **Worker**:
  - `ia.ts`: rutas `POST /api/ia/boleta/foto` (`receipt.photo`) y `/api/ia/boleta/voz` (`receipt.transcribe` y luego
    `receipt.voice`, en ese orden, como pide `notePairing`). Alcance `viva`: una cuenta solo Grupos también las usa.
    Prompt portado de `ReceiptSplitService`; la boleta vuelve normalizada.
  - `groupsWrite.ts`: reparto en céntimos, port de `ReceiptSplitLogic.shares` (céntimo que rota, proporcional por mayor
    resto, descuentos, nulo si alguien queda en negativo) y `parseExactExpense` / `gastosDeCuotas`.
  - `app.ts`: `POST /api/grupos/gasto-exacto`. Valida que las cuotas sumen el total al céntimo y lo escribe con
    `addExpense` del gateway (solo sabe reparto igual) en los menos gastos posibles. Cuotas iguales → un gasto
    normal; distintas → un gasto por cuota («La Lucha (1/3)»…). Los ids salen derivados del id base, así que reenviar
    no duplica, y un fallo a medias se retoma.
- **Página**: `DividirBoleta.tsx` + `dividir-boleta.css`, integrados en `Grupos.tsx` (capa `boleta`) y `Personas.tsx`.
  Textos `tBoleta` en `i18n/areas/grupos.ts`, 16 idiomas, sacados de las traducciones de la app más 3 propios de la
  web. `CapturaIA.tsx` exporta `fotoReducida` y `zonaDelNavegador` para reusarlas.
- **Pruebas**: `test/paridad/dividir-boleta.test.ts` (20 casos: reparto sin perder céntimos, cuotas exactas contra el
  reparto igual del gateway, la ruta de punta a punta con reenvío y fallo a medias, foto y voz con stubs, cruce de
  nombres) y la lista de rutas de `test/ia/puerta.test.ts`.

## Diferencias con el iPhone, a sabiendas

- En un grupo, una boleta con cuotas distintas queda como **varios gastos** del grupo, no uno con reparto exacto: el
  gateway de escritura no sabe `split_type exact` y está fuera de este encargo. Seguimiento: YAL-597.
- El selector de divisa de Personas solo sale en la web; el iPhone usa la principal.

## Para activarlo

No hay SQL. Basta el deploy del Worker y de la página, el de siempre. Las rutas de IA usan el binding
`GATEWAY_WEB_AI` y las tareas `receipt.*`, que el gateway ya tiene; la escritura en grupos usa
`GATEWAY_GROUPS_WRITER`, como «Nuevo gasto».
