---
name: sentry-commits-entre-maquinas
description: set-commits de Sentry fallaba en la Mini por el clon parcial sin árboles, no por el worktree; desde el 1-dic el script trae antes lo que falta
metadata:
  type: reference
  indice: entorno
  titulo: "Sentry: commits entre máquinas"
---

Medido el 2026-11-24 (build 8) y de nuevo el 2026-12-01 (build 14, pulido chico).

- El 24-nov creí que era por archivar en otra máquina. El 1-dic se midió la causa: **el repo de la Mini es un clon
  parcial con `partialclonefilter=tree:0`** (sin árboles, `remote.origin.promisor=true`). git los baja a demanda;
  la librería de git de sentry-cli no, y aborta con «object not found». Falla igual en el árbol principal de la Mini;
  en la Max (clon completo) funciona desde cualquier worktree.
- Arreglo: `scripts/sentry-subir-dsym.sh` trae antes, de una vez, los objetos que faltan de los últimos 200 commits.
  Para probarlo, un worktree `--no-checkout` sobre `origin/1.0` en la Mini (ahí faltaban objetos; en 2.3 no) y una
  release desechable `…@0.0.0+prueba-…` que se borra con `sentry-cli releases delete`.
- El token por ssh a la Mini va por stdin (`read -r T` con `<<< "$T"`); el Llavero no abre por ssh.

**How to apply:** si vuelve a fallar, mira primero `git config --get remote.origin.partialclonefilter` en la máquina
que archivó. Relacionado: [[reference-sentry-tokens-y-api]].
