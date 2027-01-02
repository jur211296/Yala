Yala
# Revisión de escapes de enero 2027: contar, atribuir a un gate y podar

---
escrito: 2027-01-01
toca: docs/verificacion/escapes/2027-01.md, docs/verificacion/revision-de-escapes.md, docs/verificacion/checklist-confiabilidad.md, tickets/backlog/2027-01-01-revision-escapes-2027-01.md, tickets/done/2027-01-01-revision-escapes-2027-01.md
cierre: cierra-sola
esfuerzo: medium
---

## Contexto
Revisión mensual de escapes aprobada por Jürgen el 17-nov-2026. Hoy es viernes 1 de enero de 2027, dentro de los días 1 a 7. La revisión anterior cubrió del 18-nov al 4-dic y quedó en docs/verificacion/escapes/2026-12.md. El método está en docs/verificacion/revision-de-escapes.md. La rama de trabajo actual es origin/2.4 (origin/HEAD).

## Qué se pide
Sigue docs/verificacion/revision-de-escapes.md.
1. Cuenta los escapes desde el día siguiente a la revisión anterior (5-dic-2026) hasta hoy, sobre la rama de trabajo, y mide aparte 1.0 y lo de 2.4 que no esté en la de trabajo, como dice el documento.
2. Cada escape pasa por un revisor que confirma o refuta la atribución. Di qué gate lo habría parado.
3. Propón ítems de checklist solo si cumplen las tres condiciones del documento. No los metas en el YAML: quedan como propuesta.
4. Archiva reglas e ítems sin disparos en 90 días solo cuando el documento lo permite, después de mirar cada uno.
5. Deja docs/verificacion/escapes/2027-01.md y un artifact visual de Claude con las propuestas. No Markdown ni PDF como entregable para Jürgen.
6. Abre el PR hacia 2.4.

Permiso explícito para un segundo simulador o el iPhone 14 por DeviceMCP si hiciera falta comprobar algo. Esta revisión es de documentación y medición; no hace falta simulador salvo que el método lo pida.

Commits y PR sin firma de IA.

## Qué NO hay que tocar
No cambies código de la app, la web, el gateway ni producción. No metas ítems nuevos en qa/checklist-confiabilidad.yaml. No despliegues. No toques marketing/.

## Cómo se sabe que está bien
Existe docs/verificacion/escapes/2027-01.md con la ventana, los conteos, la atribución revisada y el gate de cada escape. El artifact visual trae las propuestas. La poda, si hubo, queda explicada. El PR apunta a 2.4. Termina con /cerrar-total.

## Paso 0

Decisiones tomadas sin preguntar; ninguna era vital.

- **El 4-dic tenía un hueco** de 18 PRs sin medir. Se revisan y van aparte, sin mover las cifras de la ventana pedida.
- **Rama de trabajo = `2.4`**, así que no hay nada de `2.4` que medir aparte; `1.0` sí se mide.
- **El mismo arreglo repetido en varios PRs cuenta una vez.**
- **Las cuatro propuestas de diciembre se vuelven a presentar**, porque su artifact no guarda ninguna respuesta.
- **Respuesta por copiar y pegar**, no guardada en el artifact: la base de diciembre quedó vacía.
- **Sin simulador ni capturas:** solo cambian documentos.

