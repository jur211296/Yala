---
id: 2026-12-15-eval-builder-revision-de-codigo-hecho
status: done
priority: low
area: "proceso, code-review"
created: 2026-12-15
updated: 2026-12-16
card: YAL-471
source: "encargo del 15-dic-2026 (Jürgen autorizó encolarlo a las 20:03 Lima)"
---

# Probar la revisión automática de código con PRs viejos (/eval-builder): set armado, sin corrida

## Qué quedó

- **Set de prueba** en `.claude/code-review/eval/` (`cases.yaml` y `config.yaml`, de fábrica: 3 revisiones por PR a
  esfuerzo high). Lo ignorado por la herramienta (`results/`, zips) queda fuera por su propio `.gitignore`.
- **Tres PRs que metieron un bug de lógica, arreglado después**, cada uno probado en el código (el bug está en la
  punta del PR, no en su base, y un llamador real lo alcanza):
  1. PR 1429 (presupuestos con IA, lote 4): los avisos inteligentes comparan contra el monto de respaldo
     (`limitAmount`) y no contra el límite por regla (`LimiteDelPresupuesto.delPeriodo`). Arreglo: PR 1485.
  2. PR 1431 (cuotas con tarjeta): separa «En cuotas, por venir» de lo facturado, pero el «% usado · disponible» de la
     hoja de la tarjeta sigue sumando solo facturado + por facturar. Arreglo: PR 1447.
  3. PR 1217 (aviso del banco por push): cada teléfono despertado en segundo plano trae y confirma la cola del
     gateway, que la borra; si iOS lo suspende antes de subir el borrador, el movimiento se pierde. Arreglo: PR 1372.
- **Dos PRs sanos** para medir ruido: PR 908 (deshacer en Registros) y PR 938 (Bienvenida, pasos 1 y 2). Sus líneas
  solo las cambiaron funciones nuevas y pruebas, ningún arreglo.
- **Sin `REVIEW.md`**: sin corrida no hay fallos que lo justifiquen.

## Qué no se midió y por qué

- **La corrida (aciertos y ruido).** Cuesta uso del plan de Claude: 15 revisiones, $3.75–$22.50 a precio de API.
  Jürgen la cortó a los segundos: «No corras nada, no gastaremos dinero». Queda lista:
  `claude code-review eval run` (o con `reps: 1` en `config.yaml`, 5 revisiones, $1.25–$7.50).
- **Créditos API de Startup:** no sirven. La documentación de `/eval-builder` dice «API keys aren't supported» y lo
  lista entre las funciones que exigen suscripción de Claude. Armar el set también cuenta para el uso del plan.

## Trampa del entorno

El clon de `~/Yala` es parcial (filtro `tree:0`) y `find --controls-for` fallaba con «could not fetch … from promisor
remote». Se arregló con `git fetch --refetch --no-filter origin 2.4` (unos 2 min); no cambia ramas ni ficheros.

## Descartados como sanos

PR 568 (Yala IA 2.2: un arreglo posterior corrige sus líneas de clasificación por signo), PR 557 (Exportar y Vaciar:
un arreglo posterior corrige la zona de toque de su fila) y PR 642 (filtros «ver solo ocultas»: lo toca el lote de
cifras que no cuadran). Los dos primeros sirven como casos de bug en una segunda vuelta.
