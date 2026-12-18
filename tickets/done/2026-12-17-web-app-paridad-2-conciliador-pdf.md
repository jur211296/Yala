---
id: 2026-12-17-web-app-paridad-2-conciliador-pdf
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-583
source: encargo 2026-12-18-web-app-paridad-2-conciliador-pdf (parte 2 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 2/9: conciliar cuentas y tarjetas con su estado de cuenta en PDF

En el detalle de cada cuenta no archivada (bancaria o tarjeta de crédito) hay una fila «¿No cuadra con tu banco?». Abre
el conciliador de la app en una hoja: elegir el mes (o el ciclo de la tarjeta, por su día de corte) → subir el PDF del
banco o pegar su texto → revisar lo que falta en Yala, lo que tiene otro monto, lo que está solo en Yala, las cuotas ya
registradas y lo que coincide, con el saldo con el que terminaría → guardar lo marcado directo en la nube. Una tarjeta
en dos monedas se sube una vez y cada moneda se revisa en su pestaña, con su saldo.

## Qué quedó

- **Lectura del PDF, en el navegador** (`webapp/src/client/app/estadoDeCuentaPdf.ts`, sin dependencias ni IA): flujos
  comprimidos, cajas de objetos, fuentes simples y `Type0` con `ToUnicode`, formularios; las líneas y celdas por
  posición. De ahí los movimientos: fechas (ISO, `dd/mm`, `28NOV`, con o sin año; la fecha de proceso se salta),
  montos de cada banco (`1.234,56-`, `(45.90)`, `CR`), columnas CARGO / ABONO / SALDO y la moneda por la columna
  (`S/`, `US$`). PDF con contraseña o escaneado → se pide pegar el texto. El archivo no sale del navegador.
- **El motor de la app, portado** (`webapp/src/client/app/conciliadorMotor.ts`, puro): `ConciliadorMotor` y
  `ConciliadorTarjeta` — tolerancias, Yala hasta 2 días antes o 1 después, nombres que casan, monto distinto, solo en
  Yala, ajustes, cuotas (`CUOTA 02/06`, `cuota 2 de 6`, y sin número la que toca en el pago del ciclo), saldo en el
  modelo de Yala, ciclos por día de corte y los 13 períodos elegibles.
- **Worker** (`webapp/src/worker/conciliador.ts`, dos líneas en `RUTAS_DE_ESCRITURA`; `app.ts` sin cambios):
  - `POST /api/conciliador/analizar` `{cuenta, periodo?}`: el período (por defecto el último cerrado), sus líneas
    (principal y hermanas en otra moneda), sus registros, el saldo de antes, las compras en cuotas anteriores y la
    fecha de pago. Archivada o de sistema → 403.
  - `POST /api/conciliador/aplicar` `{linea, crear?, corregir?}`: crea los faltantes reusando la confirmación de
    importar (ids de la página: reintentar no duplica) y corrige montos con `web_upsert_tx_item` y el grupo `money`
    entero. No corrige transferencias, ajustes, divisiones ni cambios de signo.
- **Página**: `Conciliador.tsx` + `conciliador.css`, capa `conciliar` desde `CuentaDetalle.tsx`. Al terminar, el
  detalle y la lista se vuelven a pedir.
- **Textos** en `i18n/areas/conciliador.ts` (`tConciliador`), 16 idiomas; los que ya tenía la app salen de
  `conciliador.*` y `conciliadorTarjeta.*`.
- **Pruebas**: `test/paridad/conciliador.test.ts` (31 casos: conciliación bancaria, tarjeta en dos monedas con una
  subida, cuotas ya registradas sin duplicar, períodos, lotes, PDFs generados, texto pegado, montos y las dos rutas de
  punta a punta) y la lista de rutas de `escritura-personal/base.test.ts`.

## Diferencias con el iPhone, a sabiendas

- **El PDF lo lee un lector local, no la IA.** Los PDFs escaneados no se leen: se pega el texto o se concilia desde el
  iPhone.
- **Sin estado «conciliado»** en los registros (la app tampoco lo guarda); lo emparejado queda como está.
- Sin Bandeja, sin mover lo «solo en Yala» a otra cuenta, sin alias de nombres y sin ajuste de saldo desde la hoja.
- Lo que se registra entra sin categoría, con la nota del banco.
- Sin candado Pro en la web (decisión pendiente de Jürgen).

## Para activarlo

Nada nuevo en la base: usa `web_upsert_tx_item` de `web6_01_escritura_personal.sql`. Mientras Dan no la aplique,
guardar responde 409 `escritura_apagada` y la hoja lo dice; analizar funciona igual. Deploy del Worker y de la página:
el de siempre.
