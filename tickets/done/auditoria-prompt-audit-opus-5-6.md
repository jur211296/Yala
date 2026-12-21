---
id: auditoria-prompt-audit-opus-5-6
status: done
priority: high
area: tooling
created: 2026-12-21
updated: 2026-12-21
card: YAL-671
source: encargo 2026-12-21-auditoria-prompt-audit-opus-5-6 (solo auditoría y propuesta)
---
# Auditoría de las instrucciones de Yala para Opus 5.6

Informe: `docs/auditorias/2026-12-21-prompt-audit-opus-5-6.md`.
Comparativa para decidir: https://claude.ai/artifact/TdMokHkx68zTAq93pXJ7Jo

## Resultado

- **Lote 1, cortes seguros: 24.** Ramas borradas, punteros muertos, duplicados y contradicciones ya resueltas en otro sitio.
- **Lote 2, decisiones de Jürgen: 15**, cada una con su recomendación y la alternativa descartada.
- **Lote 3, reglas que se conservan: 35.**

No se aplicó nada. `/doctor prompt-audit` dio 26 hallazgos y 14 avisos, y las huellas de los archivos auditados son iguales
antes y después.

## Lo que más importa

Claude Code corta cada regla en unos 150.000 caracteres. De `swiftdata-cloudkit.md` no llega el 59 % y de `swiftui-ds.md`, el
11 %. Partirlas es la decisión 2.1.

## Decidido sin consultar

- El lote 2 reúne todo lo que toca la regla de CloudKit y la limpieza de simuladores, aunque sean datos vencidos: son zonas
  críticas y las aprueba Jürgen.
- Suavizar las mayúsculas, que `/doctor` propone, se descarta: la guía oficial no lo pide.
- La memoria de Frank y `~/.claude` quedan fuera del alcance. Lo que salió está en «Encontrado».
- La decisión capturada del 21-dic a las 18:29 (desplegar el servidor de 2.4) no se incorporó: este encargo solo escribe el
  informe y esta nota. Sigue pendiente para la próxima sesión.

## Qué sigue

1. Jürgen decide el lote 2.
2. Un encargo aplica el lote 1 y lo aprobado. La partición de las dos reglas largas va en otro.
