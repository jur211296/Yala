---
id: 2026-12-16-web-app-cuentas-detalle-y-tarjetas
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-16-web-app-cuentas-detalle-y-tarjetas (lote 6 de 23 de la auditoría de Yala web contra la app, YAL-533)
---
# Yala web: abrir una cuenta y ver su detalle, tarjetas y archivadas

Sexto de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.

## Paso 0

- **`/cuentas` es una sección nueva** y `/cuentas/<id>`, el detalle. Se llega desde la flecha de «Tus finanzas» y desde ⌘K.
  Cuelga del Panel: la barra lateral y la pestaña marcan Panel.
- **Desde el Panel, la cuenta se abre encima**, en una hoja, como en la app; cerrar deja el Panel donde estaba. En
  `/cuentas`, en una ventana ancha, va a la derecha.
- **Dos lecturas.** `/api/cuentas` (todas, agrupadas, con lo que suma y lo que no) y `/api/cuentas/detalle` (una cuenta y sus
  líneas en un período). La lista no carga el detalle de nadie.
- **Los saldos son los de `computeBalances`**, también el último punto de la línea: se suma fila a fila con su misma regla.
- **Lo que guarda la tarjeta y lo que guarda el ahorro se leen aparte.** Si a la nube le falta una columna, el resto sale.
- **«¿Por qué este monto?» pasa de una nota a una hoja** con el desglose. El aporte de cada cuenta es `computeBalances` de esa
  cuenta sola, así que sumados dan «Tu saldo hoy».
- **«Tu dinero hoy» sale como en la app**: solo si alguna cuenta que suma no cuenta como dinero, con lo que la persona eligió
  por cuenta (`panelMoneyAccountOverrides`).
- **El período del detalle es el suyo** (en la dirección), no el de Registros. Empieza en este mes.
- **Archivar, editar y poner las fechas de la tarjeta siguen en el iPhone**, y la pantalla lo dice.

## Qué cambia para quien usa la web

- **Una cuenta del Panel se toca** y abre su detalle: el saldo, el saldo por día, lo que entró y salió en el período que
  elijas, en qué se fue, los gastos más grandes y los últimos registros, con un enlace a todos.
- **Una tarjeta de crédito** dice cuánto pagas en el corte y hasta cuándo, lo gastado desde entonces, lo que está en cuotas,
  cuánto de la línea usas y cada compra en cuotas, que abre la suya en Cuotas. Sin sus días, dice que se ponen en el iPhone.
- **Un ahorro** dice su TREA y, si es un plazo fijo, cuándo vence.
- **Una tarjeta con varias divisas es una sola**, con el total convertido y cada divisa dentro.
- **«Cuentas»** (`/cuentas`, la flecha de «Tus finanzas») las trae todas, con las archivadas debajo y marcadas las que no suman.
- **«Tu dinero hoy»** sale debajo del saldo, y el «?» abre el desglose: qué suma, cuánto aporta cada una y qué queda fuera.

## Diferencias con la app

- «En qué se fue» trae todas las categorías y «Sin categoría»; la app, las tres primeras sin ella. Así suman lo gastado.
- En un rango que pasa de hoy, las listas tampoco cuentan lo fechado después.
- Las cuentas van por nombre, como ya iban en el Panel de la web, y no en el orden que la persona puso en la app.
- Una cuenta archivada abre su detalle; en la app, no.
- Sin el período anterior al lado, sin las barras de entradas y salidas, y sin el modo «Solo gastos», que es del lote de
  Ajustes.

## Encontrado

- **«Mostrar Grupos en el total» no se respeta en la web.** «Tu saldo hoy» sale del núcleo compartido, que suma siempre las
  cuentas de Grupos. Quien lo apagó en la app ve otra cifra. Ya era así; arreglarlo es de `shared-core`, fuera de este lote.
- **El orden de las cuentas sí está en la nube** (`accountsSortOrderNames`, por nombre) y la web no lo lee. Cabe en el lote de
  ajustes de la persona.

## Casos de Swift que no se pasaron

Los avisos antes de pagar, editar, el tamaño y la entrada de la tarjeta, la comparación con el período anterior y «Solo gastos»:
la web no los tiene.

## Para los demás lotes

- `cicloDe`, `estadoDeCuenta` y `usoDeLinea` (`lecturas/tarjeta.ts`): para la Salud financiera y el Flujo.
- `/api/cuentas` ya trae las cuentas agrupadas y las guarda `Shell.tsx`: lo que necesite la lista la recibe de ahí.

## Pruebas

- `webapp`: `npm run typecheck`, `npm test` (661) y `npx vite build`.
- Los casos de `CreditCardStatementLogicTests`, `TarjetaTresPartesTests`, `HojaCuentaTarjetaLogicaTests`,
  `AccountDetailCalculatorTests` y `PanelMoneyScopeLogicTests` que aplican, con los mismos números, y las dos lecturas contra
  la nube falsa: el último punto de la línea es el saldo en todas las cuentas, y las que suman dan el saldo del Panel.
- Recorrido en Chromium con el Worker de verdad y datos inventados, y axe (WCAG 2 A y AA) a 390, 820 y 1280 px, claro y
  oscuro, y en siete idiomas más: sin fallos y sin desbordes.
- Sin probar: datos reales y Safari.
