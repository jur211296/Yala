---
id: 2026-12-24-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-24
updated: 2026-12-24
source: encargo destrabe-diario-2026-12-24 (rutina del destrabe diario de noche, YAL-767)
---

# Destrabe diario del 24-dic: un rojo real, un choque nuevo y dos rojos falsos

## Qué cambia para quien usa la app

Nada por sí solo. Los PR arreglados y relanzados siguen su camino a 2.4 con auto-merge.

## Por PR (21:55, Lima)

| PR | Qué es | Qué se hizo | Estado |
|---|---|---|---|
| [#1700](https://github.com/jur211296/Yala/pull/1700) | Comprobación corta por zona y SECURITY.md | Rojo real: llaves en `app.sh:93` y `servidor.sh:55` | En 2.4 (21:47) |
| [#1705](https://github.com/jur211296/Yala/pull/1705) | Un solo aviso si el correo llega antes que Apple Pay | Nada: entró solo | En 2.4 |
| [#1703](https://github.com/jur211296/Yala/pull/1703) | La tarjeta del correo por canal de difusión (apagado) | Relanzado; al entrar #1705 chocó y se rebasó una vez | CI nuevo en marcha |
| [#1701](https://github.com/jur211296/Yala/pull/1701) | Conciliación, Bandeja y presupuestos | Relanzada la tanda 3, la única que faltaba | Tanda 3 corriendo, con máquina |

[#1706](https://github.com/jur211296/Yala/pull/1706) (Grupos y saldo de tarjeta) se abrió fuera de la lista y está en su primer CI. No se tocó.

## El choque de #1703 con #1705

Solo chocó un comentario de cabecera en `gateway/src/mail/liveactivityCorreo/tarjeta.ts`: se quedan los dos párrafos. El resto
del código se unió solo. Sobre la unión: tipos en verde y 1.563 pruebas del gateway en verde (94 saltadas). La corrida
relanzada de #1703 se canceló sola al subir la rama rebasada.

## Evidencia

- `bash-variable-pegada-test.sh` en verde y los pasos de `coverage-index` en verde en local, en las dos ramas tocadas.
- Cruzados #1701, #1703 y #1706 entre sí y con 2.4 (`git merge-tree`): ningún choque más.
- No corrido: Xcode ni simulador. Lo que esta sesión editó no toca Swift; lo compila el CI.

## Encontrado

El gate local no ve los scripts nuevos sin añadir a Git, y por eso #1700 llegó en rojo:
`tickets/backlog/2026-12-24-el-gate-no-mira-scripts-nuevos-sin-anadir.md`.
