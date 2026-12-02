---
id: 2026-12-01-barrido-qa-2-3-final-antes-build-16
status: done
priority: high
area: "qa, dividir-boleta, temas, grupos, bienvenida, activacion, nuevo-registro, pagos-planificados, yala-ia"
created: 2026-12-01
updated: 2026-12-01
source: "encargo 2026-12-01-barrido-final-qa-2-3-antes-build-16"
---

# Barrido final de la 2.3 en el iPhone 14 antes de la build 16

Sobre `origin/2.3` (`fcf1b79457`) más el PR del lote de cuatro bugs (https://github.com/jur211296/Yala/pull/1278), con
Yala Dev en el iPhone 14 por Device MCP contra staging. Detalle: `docs/qa/barrido-2-3-final-antes-build-16/lista.md`;
lo que queda para Jürgen: `tanda.md`. Las decisiones del Paso 0 viven en el encargo.

- **Los cuatro arreglos pasan.** Temas, propina pedida y Google al reabrir en la puerta de Grupos, en el iPhone 14; «entre
  todos» en un gasto de grupo desde un recibo, por sus tests (un grupo de 3 pide tres cuentas).
- **Regresión en verde:** Google por las dos puertas, usuario nuevo por Grupos, activar Yala completo desde solo Grupos,
  Dividir una boleta con foto y texto, crear grupo, Nuevo registro, gasto de grupo con cuenta, pagos planificados,
  Yala IA, Ajustes y Temas en claro y oscuro. La voz real no se pudo: el iPhone no oye el altavoz del Mac.
- **Card a done (1):** «Dividir una boleta» más clara.
- **Hallazgos, los tres a 2.4:** H2 (sin cuentas, tampoco se guarda un gasto de grupo; sumado a la card de H6), H3
  (instalación nueva por la puerta de Grupos: un minuto de espera y «se perderán 82 cambios») y H1 (frase sin coma en
  Dividir una boleta). Ninguno rompe un flujo sin salida, así que no hubo PR de arreglo.
- **Para el iPhone de Jürgen:** nada.
