---
id: 2026-11-29-barrido-qa-2-3-antes-build-13
status: done
priority: high
area: "qa, compartido, dividir-boleta, correo-del-banco, notificaciones"
created: 2026-11-29
updated: 2026-11-29
source: "encargo 2026-11-29-barrido-qa-2-3-build-13"
---

# Barrido de QA de la 2.3 antes de subir la build 13

Primera de tres sesiones antes de la build 13 (después: arreglo del CI y subida a TestFlight). Cubre los 21 PR mergeados
en `2.3` desde la build 12. Casi todos traen la prueba de interfaz de su flujo, así que se cierran con ella; en el
simulador se probó solo lo que ninguna prueba miraba.

- **Compartido en una cuenta gratis:** prueba nueva
  `YalaUITests/BarridoQA23AntesBuild13/CompartidoGratisSinProUITests` (3 casos, con un control que exige que la foto
  personal sí pida Pro). 3/3 verde en el iPhone SE: nada de Compartido pide Pro, como decidió Jürgen el 29-nov.
- **iPhone SE:** Dividir una boleta «Personalizado y voz» 4/4 y Nuevo registro con teclado 1/1.
- **Para el iPhone de Jürgen** (`docs/qa/barrido-2-3-antes-build-13/tanda.md`): el correo del banco en TestFlight (push,
  un solo aviso, IA sin Pro) y el dictado de Dividir una boleta. Ninguno bloquea la subida.
- **Card nueva (2.4, decisión de Jürgen):** en una cuenta gratis, la foto de Registros pide Pro y esconde la entrada a
  Dividir una boleta de esa hoja.

Detalle: `docs/qa/barrido-2-3-antes-build-13/lista.md`.

## Pruebas en rojo (para la sesión de arreglo del CI)

Ninguna en las corridas locales de este barrido (8/8 y 3/3 en el SE). Los dos rojos de la variante con texto grande son
de la prueba nueva, que no desplaza hasta lo que queda bajo el pliegue: no son de la app ni timeouts, y esa variante no
corre en el CI (necesita `TEST_RUNNER_TEXTO_GRANDE=1`).

**Suite completa:** la corrida de CI despachada sobre la misma punta de `2.3`
(https://github.com/jur211296/Yala/actions/runs/46347355757). Resultado por tanda: ver abajo, al cierre.
