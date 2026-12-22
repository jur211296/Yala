---
id: aplicar-limpieza-opus-5-6
status: done
priority: high
area: tooling
created: 2026-12-21
updated: 2026-12-21
card: YAL-672
source: encargo 2026-12-21-aplicar-limpieza-opus-5-6
---
# Limpieza de las instrucciones de Yala para Opus 5.6

Aplica lo aprobado del informe `docs/auditorias/2026-12-21-prompt-audit-opus-5-6.md`. Solo documentación: nada de la app.

## Resultado

- **Lote 1: los 24 cortes seguros.** `/abrir` vuelve a mirar la rama de trabajo, `Secrets.xcconfig` va enlazado y nunca
  copiado, y se van ramas borradas, punteros muertos y pendientes ya hechos.
- **Lote 2: 5 de 15.** Frank deja de repetir `CLAUDE.md` (2.7), git (2.9), una sola corrida de interfaz en el gate (2.10),
  `/review-plan` sin preguntas genéricas (2.11) y las reglas de Yala por encima de las skills de terceros, sin la copia vieja
  de `swiftui-pro` (2.12).
- **Protegidos, sin tocar:** 2.1 a 2.6, 2.8, 2.13, 2.14 y 2.15, y las 35 reglas del lote 3.

## Decidido sin consultar

- **1.24 no se aplicó literal.** Su «Viejo» arrastraba la regla del `actions` builder de un `.alert`, que no es duplicada y
  se habría borrado. Se fundieron las dos repetidas y esa se queda.
- Se regeneró también el índice de `testing.md`: copia los títulos y 1.13 cambió uno.
- Dos decisiones de Jürgen del 21-dic (desplegar el servidor de 2.4 y publicar `/pro` desde `1.0`) no se incorporaron: son
  órdenes de despliegue y este encargo solo escribe sus archivos.

## Encontrado, fuera del alcance

- `.github/workflows/qa.yml:1541` y comentarios de `YalaTests/` y `YalaUITests/` siguen nombrando la «Lista Negra».
- `.claude/workflows/ui-audit.js:235`, `qa/scripts/add-l10n-key.sh:18` y `:58` y comentarios de `Yala/` citan `UI-PATTERNS.md`
  y `L10N.md`, que no existen. Ya pasaba antes.
- El rango `ingreso-gasto.md:77-81` de `qa/checklist-confiabilidad.yaml` sigue en su sección, aunque la frase final cambió.

## Qué sigue

La partición de las dos reglas largas (2.1) va en un encargo propio, con los punteros de la checklist.
