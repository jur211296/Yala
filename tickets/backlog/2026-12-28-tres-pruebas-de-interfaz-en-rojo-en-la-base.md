---
id: 2026-12-28-tres-pruebas-de-interfaz-en-rojo-en-la-base
status: backlog
priority: medium
area: "qa, panel, statistics"
created: 2026-12-28
updated: 2026-12-28
owner: frank
source: "gate del lote YAL-791"
---

# Tres pruebas de interfaz llevan rojas en 2.4 por cambios de pantalla

Medido el 28-dic-2026 en el iPhone 17 Pro: las tres caen igual con la app de la base (`3427a245cf`) y con la del lote
YAL-791. La app no falla; las pruebas se quedaron viejas.

- `PanelDashboardUITests/test_opensPanelAndSectionsConfig` y `test_hidingSectionRemovesItFromPanelAndPersists`: no
  encuentran el interruptor de Planificación en «Configurar panel». El 27-dic entró arriba la fila «Cifra principal»
  (`347ea48fb5`) y empuja el interruptor fuera de la media altura: la lista llega hasta «Tendencias» y Planificación no se
  monta (visto en el simulador el 29-dic, YAL-831). Hay que bajar hasta él.
- `PulidoTextoGrandeLimpiezaOtraMoneda23UITests/test_1_resumenAccesos_textoAlMaximo`: busca los accesos
  `insights_goto_*` de Estadísticas › Resumen, que ya no existen en `Yala/`. Sobra la prueba.

## Hecho cuando

Las dos primeras pasan y la tercera se borra. Revisar antes del 2027-01-11.
