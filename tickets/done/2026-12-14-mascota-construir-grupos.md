---
id: 2026-12-14-mascota-construir-grupos
status: done
priority: medium
area: groups
created: 2026-12-14
updated: 2026-12-15
card: YAL-449
source: "Pieza 3 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026: puntos 19, 20 y 22 OK; punto 21, opción A."
---

# Mascota Yala IA en Grupos: empezar, invitar, saldos en el total de Compartido y cuentas claras

Card: [YAL-449](https://linear.app/yala-pe/issue/YAL-449). Depende de la pieza 1 (componente, card YAL-447).

## Hecho cuando

- [x] 19 · Presentación de Grupos: la Gota entre la ilustración y el título, con «Divide gastos con quien quieras. Yo llevo la cuenta.»
- [x] 20 · Grupo creado: la Gota en el sitio del avión, y el mensaje pasa a «Listo. Te preparo el enlace; quien lo abra entra al grupo.»
- [x] 21 (A) · Una frase en el total de Compartido mientras alguien deba algo; se calla si nadie debe; sin cifras con «Ocultar montos»; sin rojo y sin señalar a una persona sola. «Para quedar a mano» y los «Saldar» no cambian.
- [x] 22 · Grupo en cero: «Nadie debe nada en <grupo>. Si alguien suma un gasto, te aviso.» una vez por saldo, en la pestaña Saldos.
- [x] Textos en los 16 idiomas (tabla `MascotaGrupos`), pruebas en `YalaTests/MascotaGrupos/`.

## Resolución (2026-12-15)

**Qué cambia para quien usa la app.** La Gota aparece en cuatro sitios de Grupos. En la presentación y al crear un grupo,
animada (y quieta con «Reducir movimiento»). En el total de Compartido, quieta y pequeña al lado de una frase que cuenta
dónde te deben y dónde debes tú: lo que te deben no nombra a nadie si es una sola persona ni lleva montos; lo que debes
lleva nombre y monto, porque es lo que tienes que hacer. Como mucho tres frases; el resto, «Hay más saldos en tus otros
grupos». En un grupo saldado, en la pestaña Saldos, la Gota dice una vez que nadie debe nada; la siguiente visita al
mismo saldo ya no. Con la mascota apagada (Ajustes › Mascota › Grupos, o la general) todo queda como antes.

**Pruebas.** Unitarias: `MascotaGruposFraseTests` (12 casos: una deuda, varias, ninguna, dos divisas, más de tres
frases, montos ocultos, una vez por saldo, las 11 claves en los 16 idiomas). Interfaz: `MascotaGruposCapturasUITests`
(los cuatro sitios en claro y oscuro; montos ocultos sin cifras; «Cuentas claras» no repite). Con `YALA_MASCOTA_OFF=1`
saca el «antes» (mascota apagada = pantalla de siempre).

**Capturas** (Yala Dev, iPhone 17 Pro, iOS 27.2): `~/Claude/entregas/2026-12-15-mascota-construir-grupos/evidencia/`,
`antes-*` y `despues-*` de los puntos 19-22, claro y oscuro.

### Decidido sin consultar

- **Punto 21 va en `GroupSummaryHeader`, no en `GroupBalanceHero`.** El encargo nombraba `GroupBalanceHero`, pero el
  total de Compartido (Te deben en total · Debes · Te deben) es `GroupSummaryHeader`; `GroupBalanceHero` es la cifra
  dentro de un grupo. La frase va bajo «Debes / Te deben», encima de «Dividir una boleta».
- **Punto 22 va en la pestaña Saldos del grupo**, bajo «Estás a mano en este grupo», que es donde el grupo ya dice que
  está saldado. «Una vez por saldo»: la huella es el conjunto de pagos del grupo; un pago nuevo que vuelva a dejarlo en
  cero la dice otra vez. Se guarda en `UserDefaults` (`mascotaGruposCuentasClarasVistas`).
- **La frase del 21 cuenta solo grupos** (no las personas de la sección Personas).
- **«Ocultar montos» = el del entorno o el del Panel** (`panelAmountsHidden`), porque Compartido no recibe el del entorno.
- **En el 20, la frase sustituye al mensaje** de «grupo creado» (no se suman dos textos); con la mascota apagada vuelve el de siempre. Al añadir una persona (no un grupo), sin mascota.
- **En el 19, la frase va en una línea bajo la Gota**, entre la ilustración y el título.
- **Lo que debes siempre entra en la frase**, aunque haya muchos grupos que te deben: se recortan los «te deben».
- **`GroupsEmptyStepsCard` no se tocó**: ninguno de los cuatro puntos cae ahí.
- **Ampliaciones fuera del toca**: `Yala/App/Logic/MascotaGruposFrase.swift` (la lógica de la frase, probada aparte),
  `GroupsContainerView` y `GroupDetailView` (solo pasan los datos), `DevSeedGroups` + `UITestHooks` (semilla
  `-uitest-seed-group-cuentas-claras`, «Cena saldada»: la de `grupos-saldado` solo te salda a ti y el grupo no queda en
  cero) y `YalaUITests/MascotaGrupos/`.

### Saltado o asumido sin preguntar

- La clave de «Cuentas claras» no se borra con «Vaciar datos» (no está en `DataWipeService`): como mucho, tras vaciar, un grupo nuevo saldado no repetiría la frase si coincidiera la huella, que no puede (los pagos son nuevos).
- Sin QA en el iPhone: todo se ve en el simulador.

### Lección

- El seed «saldado» de Grupos salda **tu** parte, no el grupo: para probar «el grupo está en cero» hace falta una semilla
  donde todos queden a mano.
