---
id: 2026-12-15-barrido-qa-2-4-build-3-hecho
status: done
priority: medium
area: qa
created: 2026-12-15
updated: 2026-12-15
card: YAL-467
source: Encargo «Barrido QA de 2.4 antes de la build 3» (card YAL-467), pedido de Jürgen del 15-dic
---

# Barrido QA de 2.4 antes de la build 3 — hecho

**La subida puede seguir: sí**, porque ningún hallazgo grave viene de 2.4.

- Informe: `docs/qa/barrido-2-4-build-3/informe.md`. Tanda para Jürgen: `docs/qa/barrido-2-4-build-3/tanda.md`.
- Artifact: https://claude.ai/artifact/1rhicjFVJMKY8TUFHnJgHJ
- Hallazgos: `tickets/backlog/2026-12-15-barrido-qa-2-4-build-3-hallazgos.md`. Abierto, solo YAL-470.
- Pruebas nuevas: `PresentacionGruposCabeUITests`, `PermisoDeAvisosConYalaIAUITests`, `PrimerRegistroSoloUnaVezUITests` e
  `ImportUndoTrasVaciarTests`.

## Datos de prueba en la cuenta real

Ninguno creado, ninguno borrado. Yala no se abrió en el iPhone 14.

## Decidido sin consultar

- Arreglar H2, H3 y H4 en este PR: cada uno toca una o dos vistas o servicios.
- H2: esconder la mascota si no cabe, que es la regla ya decidida de su componente, en vez de encoger el título.
- H4: el registro de deshacer se borra también al cerrar sesión, porque guarda importes de quien estaba antes.
- El mismo arreglo de la prueba del gateway que trae #1498, autorizado por Frank para no esperar a ese PR.
- Pasar 4 min del tope de pruebas de interfaz para repetir las clases ligadas a los arreglos.

## Lección

Una prueba con una fecha fija y un servidor que caduca a los 30 días es una bomba con fecha: es la segunda en tres días
que deja 2.4 sin poder mergear. Toda prueba del gateway que lea la cola fija también el reloj.
