---
name: feedback-cola-de-ci-se-ordena-no-se-espera
description: Ante una cola de CI larga, Jürgen quiere saber si cada corrida hace falta y cuánto cuesta ordenarla; aprobó cancelar lo que se iba a tirar y quitar el tope
metadata:
  type: feedback
  indice: raiz
  titulo: "La cola de CI se ordena, no se espera"
---

Una cola de CI larga no se espera sin más: se mide qué corridas hacen falta y se propone ordenarla. El 2026-12-04, con
13 corridas de macOS en cola y 10 PR contra 2.3.1, Jürgen preguntó «¿por qué tantas? ¿todas son necesarias?», luego
«¿qué significa en esfuerzo y tiempo?», y aprobó: cancelar la nocturna atrasada y un push viejo de la rama, cancelar el
CI de los 9 PR que iban a chocar igual con el PR de índices, dejar entrar ese primero y actualizar los demás una vez
cada uno. Y quitó el tope de 4 h del encargo: «cerremos bien esto».

**Why:** cada merge dejaba en conflicto a los PR que editaban los mismos índices y el vigía les reiniciaba el CI; la
espera pasiva costaba 2-3 veces los runners y terminaba de noche.

**How to apply:** antes de vigilar una cola, lista las corridas (`actions/runs?status=queued`) con su evento y rama, mira
qué corridas se van a invalidar por un merge pendiente y da la cuenta en runner-minutos y hora de reloj. Cancelar
corridas ajenas o empujar a ramas de otros, con su OK. Relacionado: [[feedback-no-esperar-ci-ajeno]].
