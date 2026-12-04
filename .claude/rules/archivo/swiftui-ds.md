---
description: ARCHIVO de swiftui-ds.md — entradas retiradas de la regla viva con su porqué. No se carga sola; se lee cuando una línea de la regla viva o un ítem de la checklist apunta aquí.
paths:
  - ".claude/rules/archivo/**"
---
# Archivo de `swiftui-ds.md`

> **Qué es.** Entradas que salieron de `.claude/rules/swiftui-ds.md` en la poda del 2026-12-04 (revisión mensual de
> escapes; el método, en `docs/verificacion/revision-de-escapes.md`). **Nada se borró**: el texto está entero, tal
> como estaba en `origin/2.3.1` ese día.
>
> **Dos motivos, y solo dos.** *Cubierta*: la lección la comprueba un ítem de `qa/checklist-confiabilidad.yaml`
> en la revisión de cada PR que toque su disparador, y en la regla viva queda una línea con el título y el
> ítem. *No aplica*: describe código que ya no existe (medido con `git grep`, sin contar comentarios); no deja
> línea.
>
> **Para devolver una entrada a la regla viva**, cópiala de aquí, quita su línea de la regla y corrige los
> `regla:` del ítem que la cite. Las secciones `§N` no se renumeran: un `§` es una dirección estable.

## §1 · `.compact` eliminada, y sus dos vistas borradas

> Archivada el 2026-12-04 desde `.claude/rules/swiftui-ds.md` (línea 905 de `origin/2.3.1` ese día). **No aplica**:
> `AnimatedMeshBackground` y `MeshConfigResolver` no se declaran ni se usan en ningún fichero de código (`git grep`
> sin comentarios), y `YalaBackgroundVariant` tiene cuatro casos sin `.compact`. La línea 900 de la regla viva ya
> dice «4 (`.compact` eliminada)» y detalla las cuatro variantes, así que no se pierde ninguna regla operativa
> (revisor independiente, 2026-12-04).

- `.compact` ELIMINADA. `AnimatedMeshBackground` + `MeshConfigResolver` borrados (dead code).
