---
name: parar-una-tanda-es-parar-al-que-la-encadena
description: Matar el guion de capturas no para la tanda si un subshell encadena varias llamadas; el padre lanza la siguiente y dos tandas se pisan en el mismo simulador
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Parar una tanda de capturas: mata al que la encadena"
---

El 25-dic-2026 (YAL-42) paré una tanda con `pkill -f cap.sh` y relancé otra. El subshell `( cap.sh …; cap.sh … )` seguía vivo y
lanzó la llamada siguiente: dos tandas en los mismos dos simuladores durante ~4 min. Se notó porque salían el doble de capturas
de las esperables. Hubo que borrar y repetir todo lo posterior.

**Why:** una captura contaminada parece buena: es de la misma app, pero puede ser de otra propuesta.
**How to apply:** tras parar, `ps axo pid,ppid,command | grep cap` y mata también al padre antes de relanzar. Si el ritmo de
capturas no cuadra con la espera por toma, sospecha antes de mirarlas. Relacionado: [[maquetas-por-argumento-en-un-build]].
