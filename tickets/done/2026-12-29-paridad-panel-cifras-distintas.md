---
id: 2026-12-29-paridad-panel-cifras-distintas
status: done
priority: high
area: "web, panel"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/panel/GraficaGasto.tsx
  - webapp/src/worker/data.ts
  - webapp/src/worker/lecturas/cambio.ts
  - webapp/src/worker/lecturas/cuentas.ts
  - webapp/src/worker/lecturas/panel.ts
  - webapp/src/worker/lecturas/registros.ts
  - webapp/src/worker/lecturas/saludFinanciera.ts
---
# Paridad app y web: Panel: las mismas cifras en las tarjetas

**Qué gana la persona.** Últimos registros, saldo filtrado, gasto del mes, racha y ganancia por cambio dan lo mismo.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-panel-cifras-distintas`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿«Tu gasto del mes» cuenta lo que tiene fecha futura? Recomendación: hasta hoy: es lo que ya gastaste. Lo que viene tiene su propia tarjeta.

## Arreglos

### «Últimos registros» no enseña los mismos registros (PANEL-02, alta)

- **En el iPhone:** Los cinco que registraste más recientemente, dentro del período elegido y con los filtros puestos.
- **En la web:** Los cinco con la fecha más reciente, de cualquier período y sin filtros; también los que tienen fecha futura.
- **Ejemplo, y prueba de cierre:** Hoy, 29 de diciembre, registras un gasto con fecha 1 de diciembre: en el iPhone sale el primero; en la web no sale si tienes cinco con fecha posterior. Con «Mes pasado», la web sigue enseñando los de diciembre.
- **Arreglo:** Web: pedir los últimos por fecha de creación con el período y los filtros del Panel.
- **Código iPhone:** `Yala/App/ViewModels/PanelViewModel.swift:2667`, `Yala/App/ViewModels/PanelViewModel.swift:2680`
- **Código Web:** `webapp/src/worker/data.ts:78`, `webapp/src/client/app/Panel.tsx:204`

### Comprar divisa pasando dinero entre tus cuentas no cuenta en la web (PANEL-07, alta)

- **En el iPhone:** Pasar soles a tu cuenta en dólares cuenta como compra, con la tasa que pusiste.
- **En la web:** Descarta toda transferencia: la tarjeta no sale o enseña otra cifra.
- **Ejemplo, y prueba de cierre:** Pasas 3,700 soles y entran 1,000 dólares; hoy el dólar está a 3.80. El iPhone dice que ganaste 100 soles; la web no enseña la tarjeta.
- **Arreglo:** Web: contar las transferencias con otra moneda al otro lado como compra o venta, igual que la app.
- **Código iPhone:** `Yala/App/Logic/FXPnLLogic.swift:182`, `Yala/App/Logic/FXPnLLogic.swift:185`
- **Código Web:** `webapp/src/worker/lecturas/cambio.ts:180`

### «Tu saldo hoy» no sigue la cuenta que filtras (PANEL-08, alta)

- **En el iPhone:** Con una o varias cuentas filtradas, la cifra grande y la ganancia por cambio son las de esas cuentas.
- **En la web:** La cifra grande y la ganancia por cambio son siempre las de todas tus cuentas.
- **Ejemplo, y prueba de cierre:** Filtras por BCP, que tiene 1,200 de tus 5,000: el iPhone dice 1,200; la web, 5,000.
- **Arreglo:** Web: calcular saldo, dinero y ganancia por cambio con las cuentas filtradas.
- **Código iPhone:** `Yala/App/Views/Panel/HeroMonthView.swift:31`, `Yala/App/Logic/PanelBalanceScopeLogic.swift:24`
- **Código Web:** `webapp/src/client/app/Panel.tsx:235`, `webapp/src/worker/lecturas/cambio.ts:20`

### «Tu gasto del mes» deja fuera lo que tiene fecha de los próximos días (PANEL-11, media)

- **En el iPhone:** Cuenta todo el mes, hasta el último día.
- **En la web:** Cuenta del día 1 a hoy.
- **Ejemplo, y prueba de cierre:** El 29 registras un gasto de 200 con fecha 31: el iPhone lo suma; la web no lo suma hasta el 31.
- **Arreglo:** Web: usar el mes entero en esta tarjeta. Conviene confirmar primero cuál de las dos reglas quieres.
- **Nota:** El resto de períodos de la app sí cierra hoy; solo esta tarjeta mira el mes entero.
- **Código iPhone:** `Yala/App/Logic/GastoDelMes/GastoDelMesCalculo.swift:90`, `Yala/App/Views/Panel/TuGastoDelMes/TuGastoDelMesWidget.swift:254`
- **Código Web:** `webapp/src/worker/lecturas/panel.ts:183`, `webapp/src/worker/lecturas/periodos.ts:58`

### La racha se queda corta si llevas más de cuatro meses (PANEL-12, media)

- **En el iPhone:** Cuenta todos los días seguidos con registros.
- **En la web:** Normalmente mira unos 120 días atrás y la racha se queda ahí (más si un presupuesto o el período elegido obligan a leer más).
- **Ejemplo, y prueba de cierre:** Con 200 días seguidos registrando y «Este mes» elegido: el iPhone dice 200 días seguidos; la web, 121.
- **Arreglo:** Web: seguir leyendo hacia atrás mientras la racha no se corte.
- **Nota:** Con «Este año», o con un presupuesto anual, mira más atrás.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleLogica.swift:333`, `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleCargador.swift:178`
- **Código Web:** `webapp/src/worker/lecturas/saludFinanciera.ts:332`, `webapp/src/worker/lecturas/saludFinanciera.ts:370`

### Los días 1 y 2 falta en la web la línea «Día N de 31» con atajos a otro período (PANEL-36, baja)

- **En el iPhone:** Dice «Día 1 de 31» y ofrece ver los últimos 30 días; no enseña variaciones.
- **En la web:** No avisa de que el mes acaba de empezar ni ofrece en esa línea los últimos 30 días o el mes anterior.
- **Ejemplo, y prueba de cierre:** El 1 de enero, con «Este mes», las cifras del período salen casi en cero sin explicación; el saldo se ve igual.
- **Arreglo:** Web: la misma línea bajo la cifra y sin variaciones esos dos días.
- **Código iPhone:** `Yala/App/Views/Panel/PanelMonthStartLine.swift:28`, `Yala/App/Logic/PanelEarlyMonthLogic.swift:25`
- **Código Web:** `webapp/src/client/app/Panel.tsx:284`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-827). Pruebas en `webapp/test/paridad-panel/` y `YalaTests/ParidadPanel/`.

- **PANEL-02** «Últimos registros» va por fecha de registro, dentro del período y con los filtros del Panel (`/api/panel/ultimos`). El gasto del día 1 registrado el 29 sale el primero.
- **PANEL-07** Un traspaso con otra divisa al otro lado cuenta como compra, a la tasa de sus dos importes: S/ 3,700 a US$ 1,000 y el dólar a 3.80 dan S/ 100.
- **PANEL-08** Con cuentas filtradas, el saldo, «Tu dinero hoy», las entradas y salidas del mes y el tipo de cambio son los de esas cuentas: S/ 1,200, no S/ 5,000. El filtro de moneda no los mueve, como en el iPhone.
- **PANEL-11** Se cambió el iPhone, por decisión de Jürgen: «Tu gasto del mes» cuenta hasta hoy.
- **PANEL-12** La racha se lee hacia atrás mientras no se corte: 200 días dicen 200.
- **PANEL-36** Los días 1 y 2 de «Este mes» sale «Día 1 de 31» con dos atajos, sin comparar con el mes anterior.
