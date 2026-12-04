---
name: heredoc-sin-comillas-ejecuta-los-backticks
description: Texto markdown con `código` pasado por un heredoc SIN comillas: zsh ejecuta cada `…` como comando y lo borra del texto.
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "Heredoc sin comillas ejecuta los backticks"
---

Un cuerpo de PR, un ticket o cualquier markdown con comillas invertidas se escribe con la herramienta Write o con un
heredoc entre comillas (`<<'EOF'`), nunca `<<EOF` ni dentro de un `python3 - <<EOF` que interpole variables.

**Why:** 2026-10-18, PR #547. Rellené el cuerpo del PR con `python3 - <<EOF` para interpolar una ruta: zsh intentó
ejecutar 60 nombres (`SyncCapability`, `gateway/RUNBOOK.md`, `/Users/jur/Yala`…) y los sustituyó por vacío. No corrió
nada porque ninguno era ejecutable, pero el texto quedó mutilado y pudo correr un script del repo con permisos.

**How to apply:** para interpolar una ruta en un script que lleva markdown, pásala por argumento o variable de entorno
y deja el heredoc entre comillas. Relacionado: [[el-sello-cubre-el-encargo]] (heredoc con markdown, siempre…).

**Se repitió el 2026-11-17** (escapes y poda): `python3 - <<EOF` con motivos de archivo que llevaban
`CKConstants`, `Yala/`, `[STALE]`; zsh intentó ejecutarlos. Si el texto lleva backticks y necesitas una ruta,
`export S=…` y `<<'EOF'` con `os.environ['S']`.

**Tercera vez el 2026-11-29** (Dividir una boleta): `python3 - <<EOF` para interpolar `$SP` borró dos comentarios de
documentación del Swift (`amount`, `nil`…) y solo lo vi por el ruido de «command not found». Desde ahí, por defecto:
`python3 - "$SP" <<'EOF'` y la ruta en `sys.argv[1]`, aunque el texto parezca no llevar backticks.
