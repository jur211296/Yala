---
id: 2026-12-18-restaurar-configuracion-max-sentry
status: done
priority: high
area: "release, infraestructura"
created: 2026-12-18
updated: 2026-12-18
card: YAL-554
source: "build 5 de 2.4 a punto de salir sin avisos de errores (16-dic)"
---

# La Max tenía la configuración pisada y la subida no lo notaba

El 16-dic a las 05:19 una sesión copió `Secrets.xcconfig.template` sobre `Secrets.xcconfig` dentro de un worktree de la Max. En el worktree ese fichero es un enlace al de `~/Yala`, así que `cp` pisó el original de la máquina. Todo compilaba igual, pero un build archivado ahí salía con `SENTRY_DSN` vacío: sin avisos de errores ni caídas. `asc-preflight.sh` no miraba esa clave.

## Hecho cuando

La Max vuelve a tener su configuración, y la subida a TestFlight se frena si el DSN llega vacío al archivado.

## Resolución (2026-12-18)

- **Max restaurada** desde la Mini (la Mini, distinta de la plantilla y con DSN; la Max, idéntica a la plantilla). Copia de respaldo del pisado fuera del repo, en `~/Claude/entregas/2026-12-18-restaurar-configuracion-max-sentry/respaldo/` de la Max. Comprobado con `cmp`, sin mostrar contenido: distinto de la plantilla e igual al de la Mini. El único worktree vivo de la Max lo enlaza bien.
- **`scripts/asc-preflight.sh`** frena (salida 1) si `SENTRY_DSN` del `Info.plist` del archivado está vacío, sin sustituir (`$(`), cortado por el `//` o sin `@`; mismo criterio que `ErrorReportScrubLogic.usableDSN`. Nunca imprime el valor.
- **Banco `qa/scripts/asc-preflight-test.sh`**: 8 casos con archivados de mentira; contra el preflight anterior fallan 6. No está en el CI: usa `plutil`, que el runner Ubuntu de `coverage-index` no tiene. Además, con un archivado real (2.3 build 12): pasa tal cual y frena con el DSN vaciado.
- **Guarda en `.claude/worktree-enlaces`**: nunca copiar la plantilla a través del enlace; para probar con ella, `rm` del enlace antes. Los workflows de `.github/` no se tocaron: en el runner de GitHub no hay original y la copia es legítima.
