---
id: 2026-12-17-eval-builder-prueba-minima-max
status: done
priority: low
area: "proceso, revisión de código"
created: 2026-12-17
updated: 2026-12-17
card: YAL-519
source: "encargo 2026-12-17 · prueba mínima de /eval-builder en la Max (5 revisiones, solo con el plan)"
---

# Prueba mínima de la revisión de código con IA: se corrió

## Resultado

Resumen visual (público): https://claude.ai/artifact/7xNMQvVi7toAHePDzAmoE7

**Se corrió una vez, con 5 revisiones (una por PR)**, el 17-dic hacia las 17:15 Lima, en la Max, con
Claude Code autenticado como la cuenta del plan Team de Yala, sin clave de API. Jürgen confirmó ese
mismo día que el uso extra está apagado, sin créditos ni compra automática.

Lo que imprimió la herramienta (corrida `2026-12-17T22-14-51Z`):

```
Recall      2 of 3 findings caught
Noise       9.5 comments per review of a healthy PR, 2.5 of them important (5 important not labelled yet)
Comments    9.0 per review
Margin      recall could be 21% to 94% with 3 findings. About 20 bug PRs is a good size to tune on
Cost        $11.89 for 5 reviews on claude-opus-5-5
REVIEW.md   none in this repo, so the reviews ran without one
```

## Por caso

| PR | Error que debía encontrar | ¿Lo encontró? |
|---|---|---|
| 1429 (arreglado en 1485) | Avisos inteligentes medidos contra el límite guardado y no contra el visible cuando el presupuesto sigue una regla | **Sí**, como importante: «Smart alerts compare against `budget.limitAmount`, the raw typed amount, not the limit the person actually sees.» |
| 1431 (arreglado en 1447) | Lo apartado en cuotas deja de contar en el uso de línea de la tarjeta | **No**. 8 comentarios sobre otras cosas del PR; ninguno mira la línea disponible |
| 1217 (arreglado en 1372) | El push del banco despierta a todos los teléfonos y cada uno vacía la cola del servidor | **Sí**, como importante (misma causa, otro síntoma): «Every device with a registered token receives the push at the same moment and calls `syncFromPush`.» |

## Ruido en los PRs sanos

- PR 908 (deshacer en Registros): 10 comentarios, 1 importante (el botón «Deseleccionar todo» con
  la selección filtrada).
- PR 938 (bienvenida 2.3, primera cuenta): 9 comentarios, 4 importantes (doble toque crea la
  primera cuenta dos veces; hoja de borrar los de prueba que puede abrir vacía; tema de pregunta que
  va a la ruta de chat en la prueba gratuita; ocultar secciones del Panel al terminar el paso 2).
- No se etiquetó ninguno: etiquetar (real / no vale la pena) es decisión de Jürgen.

## Qué ajustar después (propuesta, nada aplicado)

1. Etiquetar los 5 comentarios importantes de los PRs sanos (`claude code-review eval show --extras`
   y `label`). No gasta uso del plan.
2. Regla candidata para `REVIEW.md`: «Si un PR cambia qué entra en un total o mueve un monto de un
   campo a otro, revisa a todos los que leen ese total y di cuáles quedan desalineados.»
3. Regla candidata para el ruido: «Documentación desactualizada o rendimiento sin caso medible es
   nit, no importante.»
4. Segunda vuelta: todavía no. Repetir igual con 5 PRs solo mueve la cifra por suerte; antes conviene
   crecer el set hacia ~20 PRs con error.

## Costo

- Estimado por la herramienta: de 1,25 a 7,50 USD. Real: 11,89 USD a precio de API (2,38 por
  revisión), del uso del plan.
- Se pasó `--max-cost 8` como red, pero las revisiones corren de 4 en 4 y el tope corta entre
  tandas: la quinta ya estaba en marcha. Fueron exactamente las 5 revisiones autorizadas.

## Saltado o asumido sin preguntar

- No se volvió a mirar el uso extra en el navegador: el encargo trae la confirmación de Jürgen.
- El repo compartido era superficial: se completó el historial con `git fetch --unshallow` (solo
  añade objetos).

## Decidido sin consultar

- `config.yaml` queda con `reps: 1`: la herramienta no acepta repeticiones por línea de comandos, y
  el encargo prevé commitearlo. La próxima corrida, si se quiere más estable, vuelve a 3.
- Tope de costo de 8 USD en la corrida, como red adicional.
- Modelo de revisión y juez: el de la sesión (Opus 5.5), nivel high del `config.yaml`.

## Gate

- Índices generados y bancos de índices en verde; 38 de 39 pasos del CI local en verde.
- En rojo, solo `qa/scripts/sim-lock-test.sh`: **cuenta los `xcodebuild` de toda la máquina**, y una
  sesión de centro-de-mando (lote 7 de Mando) compiló sin parar en la Max de 17:30 a 19:10 Lima.
  Se esperó 60 min con un vigía; seguía ocupado. Jürgen eligió entonces commitear sin ese banco
  (opción B, 17-dic): el CI (`coverage-index`, requerido) lo corre limpio antes del auto-merge.

## Lección

- El estimado de costo de `/eval-builder` se queda corto en Yala (2,38 USD por revisión frente a
  1,50 de techo): los PRs son grandes. Para presupuestar la próxima vuelta, usar el costo por revisión
  que `show` da tras esta corrida, no el rango de fábrica.
- `--max-cost` no es un tope duro con 4 revisiones en paralelo: puede pasarse hasta en una tanda.
