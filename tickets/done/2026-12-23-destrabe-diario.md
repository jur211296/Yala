---
id: 2026-12-23-destrabe-diario
status: done
priority: medium
area: "ci, conciliacion"
created: 2026-12-23
updated: 2026-12-23
source: encargo destrabe-diario-2026-12-23 (rutina del destrabe diario de noche)
---

# Destrabe diario del 23-dic: 15 PR de 2.4 en rojo por falta de máquina

## Qué cambia para quien usa la app

Nada por sí solo. Entraron dos arreglos en 2.4: un monto imposible ya no cierra la app, y un pago con el iPhone
bloqueado deja una sola tarjeta. Los otros 13 siguen en su CI, con auto-merge.

## Lo que se encontró

- **Los 15 rojos eran falsos.** En ningún intento de sus corridas vigentes falló una prueba: GitHub canceló trabajos sin darles máquina.
- **Dos choques de código que aún no se veían**, porque GitHub solo compara cada PR con 2.4 y no entre ellos:
  - #1664 con #1685, en cómo se guarda el saldo inicial;
  - #1682 con #1689, en la conciliación.
- **Git unió mal una línea sin marcar conflicto.** En #1682 con #1689, el gesto final de la Gota quedó en una función
  donde no compilaba. Se movió a su sitio y se ve también cuando la persona contesta el permiso de la IA.

## Por PR

| PR | Qué es | Qué se hizo | Estado a las 22:03 (Lima) |
|---|---|---|---|
| [#1676](https://github.com/jur211296/Yala/pull/1676) | Una sola tarjeta por pago con el iPhone bloqueado | Relanzada la tanda sin máquina | En 2.4 |
| [#1664](https://github.com/jur211296/Yala/pull/1664) | Un monto imposible ya no cierra la app | Relanzada la tanda sin máquina | En 2.4 |
| [#1685](https://github.com/jur211296/Yala/pull/1685) | Cifras de dinero en Grupos, ventas, tarjetas y Panel | Choque con #1664 resuelto, rama al día, corrida nueva | Compilando en el CI |
| [#1689](https://github.com/jur211296/Yala/pull/1689) | Lote chico de conciliación y Bandeja | Choque con #1682 resuelto, corrida nueva. Incluye #1682, #1680 y #1679 | CI en marcha |
| [#1691](https://github.com/jur211296/Yala/pull/1691) | El relanzado automático, hasta 6 veces | Lo relanzó el automático de hoy al terminar su intento 1 | En cola: faltan 2 tandas |
| [#1678](https://github.com/jur211296/Yala/pull/1678) | Unir dos gastos limpia tarjetas y avisos | Relanzado | Una tanda corriendo, otra en cola |
| [#1682](https://github.com/jur211296/Yala/pull/1682) | Compras en cuotas en la conciliación | Relanzado | En cola: falta 1 tanda |
| [#1671](https://github.com/jur211296/Yala/pull/1671) | El correo del banco se cruza con gastos de grupo | Relanzado | En cola: falta 1 tanda |
| [#1653](https://github.com/jur211296/Yala/pull/1653) | Ayuda de widgets, Presupuestos y logos | Relanzado | En cola: faltan 2 tandas |
| [#1690](https://github.com/jur211296/Yala/pull/1690) | Lote de pruebas y repo | Relanzado | En cola: faltan 3 tandas |
| [#1688](https://github.com/jur211296/Yala/pull/1688) | La nocturna vuelve a probar la interfaz | Relanzado | En cola: faltan 3 tandas |
| [#1683](https://github.com/jur211296/Yala/pull/1683) | La Gota en voz, foto y aviso del banco | Relanzado | En cola: corrida entera |
| [#1681](https://github.com/jur211296/Yala/pull/1681) | La Gota hace las preguntas | Relanzado | En cola: corrida entera |
| [#1680](https://github.com/jur211296/Yala/pull/1680) | «¿Son el mismo gasto?» | Lo relanzó otro proceso a las 21:41 y a las 22:05 volvió a caer sin máquina. No se relanza: va entero dentro de #1682 y #1689 | En rojo falso; entra con cualquiera de esos dos |
| [#1679](https://github.com/jur211296/Yala/pull/1679) | La Gota en la Bandeja vacía y al conciliar | Lo relanzó otro proceso a las 21:41. Va dentro de #1680, #1682 y #1689 | En cola |

Fuera de la lista: #1692 (la mascota 4/4) se canceló durante la sesión y el automático lo relanzó. #1693 (lote de dinero 3)
se abrió a las 21:36 y espera su primera máquina.

## Evidencia

- **#1685 con #1664:** compila `Yala Dev`; 659 pruebas en 79 suites, verdes. Los 39 pasos de `coverage-index`, verdes. Después
  se unió con 2.4 sin conflictos; esa última unión solo la compila el CI.
- **#1689 con #1682:** compila `Yala Dev`; 247 pruebas en 29 suites y 11 de interfaz en 5 clases de la conciliación, verdes.
  Los 39 pasos de `coverage-index`, verdes. Misma salvedad con la unión final con 2.4.
- **No corrido:** el esquema `Yala` en local ni el revisor con checklist sobre las dos uniones.

## Para el próximo destrabe

- **Cruza los PR entre sí antes de relanzar** (`git merge-tree --write-tree` por pares): los choques futuros se ven ahí.
  Relanzar el segundo de un par que choca gasta una corrida que se va a repetir.
- **Compila toda unión de dos ramas aunque Git no marque conflicto en esa línea.**
- **#1692 choca con #1682 y #1689 solo en `docs/DECISIONS.md`:** son dos entradas del mismo día; se quedan las dos.
- **Una corrida nueva consiguió máquina en menos de 3 min** (#1685) mientras otras llevaban 40 en cola. Es un caso, no una medición.
- Mientras #1691 no entre, un PR que cae en su segundo intento o después sigue necesitando `gh run rerun <id> --failed`.
