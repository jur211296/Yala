---
id: 2027-01-01-revision-escapes-2027-01
status: done
priority: medium
area: "qa, verificacion, reglas"
created: 2027-01-01
updated: 2027-01-01
card: YAL-966
source: "rutina mensual P5 de la verificación"
---

# Revisión de escapes de enero 2027: contar, atribuir a un gate y podar

Tercera revisión mensual. Ventana: 5-dic-2026 al 1-ene-2027. Informe: `docs/verificacion/escapes/2027-01.md`. Propuestas:
artifact [«Escapes de enero 2027»](https://claude.ai/artifact/3snij9gppBQpo8Q77F5xYt).

## Qué se hizo

- **Medición.** 199 arreglos en 152 PRs; 156 escapes según el blame. Ocho revisores dejaron 138 distintos: 58 de la rama,
  73 publicados y 7 sin clase. De los 58, 23 vienen de las tarjetas en vivo y los avisos de pago.
- **Propuestas.** Doce patrones por un revisor independiente: cuatro ítems nuevos, una ampliación y tres pruebas. Las cuatro
  de diciembre siguen sin respuesta y van otra vez. Nada entró al YAML.
- **Poda.** Nada archivado: el único ítem sin disparo en 90 días vigila un riesgo vivo.
- **Método.** La nocturna se mira en `workflow_dispatch`, y la ventana parte del commit medido, no del día.
- **Ticket nuevo:** YAL-968, dos widgets que pintan cifras sin decidir si llevan «≈».

## Qué se probó

- `qa/scripts/checklist-confiabilidad-test.sh`: todo en verde (31 ítems).
- Sin simulador ni pruebas de interfaz: solo cambian documentos.
