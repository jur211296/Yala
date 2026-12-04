---
name: notas-testflight-sin-emoji-y-runner-sin-maquina
description: whatsNew de TestFlight rechaza emoji (exit 5 de asc); un rojo «not acquired by Runner» es GitHub sin máquina y el check «tests» solo lo resume
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Notas de TestFlight sin emoji; runner sin máquina"
---

Medido el 30-nov-2026 al subir la 2.3 (13):

- `asc builds test-notes update --whats-new` sale con exit 5 si el texto lleva un emoji fuera del BMP
  (`'[👤]'`: «contains invalid characters»). Las notas en el repo van sin emoji; los «» y el ≈ sí pasan.
  Comprueba antes: `[c for c in texto if ord(c)>0xFFFF]` vacío.
- `asc builds uploads view` devuelve `state` anidado (`{"state":"PROCESSING"}`): un vigía que lo lee como
  cadena nunca ve el cambio.
- CI de un PR en rojo con la anotación «The job was not acquired by Runner of type hosted» = GitHub sin
  máquina macOS, no código. Se relanza con `gh run rerun --failed` cuando la corrida acaba. El check
  `tests` es el agregador: falla sin esa anotación y no cuenta como rojo real. #1237 necesitó cuatro intentos.

Relacionado: [[feedback_rerun_no_recoge_el_arreglo_de_la_base]], [[feedback_upload_ok_no_es_build_aceptado]].

Medido el 2-dic-2026 al subir la 2.3 (16): `asc builds upload --wait --test-notes` sale con exit 0 en cuanto
App Store Connect **descubre** la build («waiting for processing…»), no cuando la procesa; las notas sí quedan
cargadas. Deja además un segundo registro de subida en `AWAITING_UPLOAD` sin archivo: no es un fallo. El veredicto
lo dan `asc builds list` (`VALID`) y `asc builds uploads list` (`COMPLETE`).
