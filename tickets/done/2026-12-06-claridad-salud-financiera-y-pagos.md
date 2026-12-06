---
id: 2026-12-06-claridad-salud-financiera-y-pagos
status: done
priority: medium
area: "salud financiera, pagos planificados, primeros pasos"
created: 2026-12-06
updated: 2026-12-06
---

# Claridad en Salud financiera y pagos: presupuesto que aún no cuenta, cobertura, widget de pagos y Configurar Panel

Card: tablero-claridad-en-salud-financiera-y-pagos-pre-iw29. OK de Jürgen del 6-dic-2026 (09:56 Lima).

Cuatro hallazgos de los cierres del 18 al 20 de noviembre. Se midió primero en `origin/2.3.1` cuál seguía vivo.

## Qué cambia para quien usa Yala

1. **Presupuestos que aún no cuentan.** Desde el 23-nov un presupuesto nuevo ya cuenta en la nota del mes en curso. Con el
   Panel en un período anterior («Mes pasado», un rango viejo) la nota no lo cuenta y la hoja decía «Sin datos» sin
   explicarlo. Ahora la cápsula dice «Desde el 1 dic» y la sección explica: «Supermercado empieza a contar en tu nota el
   1 de diciembre. El período que miras en el Panel es anterior, así que esta parte aún no cuenta.» Un presupuesto de
   fechas que ya terminó no promete fecha.
2. **Próximos pagos y cobertura.** Ya resuelto por el rediseño de la hoja (22/23-nov): «Te falta pagar este mes» lista solo
   los pagos del mes y «N pagos pendientes hasta el 31 de …» cierra el mismo día. Queda fijado con un test.
3. **Widget de Pagos planificados.** Ya enseñaba el pago de dentro de 11 días con el mes de hoy (arreglo del 25-nov). Con el
   Panel en «Mes pasado» el widget mira ese mes y su vacío decía «Sin pagos próximos». Ahora dice «Nada pendiente en
   octubre 2026 · Tus próximos pagos se ven con el período de este mes».
4. **Configurar Panel con Primeros pasos a medias.** Lo que se enciende sale enseguida. Con el mazo a medias, cada
   interruptor dice lo que el Panel enseña de verdad (una sección que el mazo aún oculta sale apagada); encenderla la
   enseña al cerrar, y apagarla la quita.

## Pruebas

- `YalaTests/ClaridadSaludYPagos/ClaridadSaludYPagosTests` (cuatro suites, una por arreglo, con los textos en los 16 idiomas).
- `YalaUITests/ClaridadSaludYPagos/ClaridadSaludYPagosUITests`: la hoja con presupuestos que aún no cuentan y «Configurar
  Panel» con el mazo en el paso 3.
- Capturas: `ClaridadSaludYPagosCapturasUITests` (a mano).
