---
name: ejemplo-de-un-ticket-en-el-store-uitest
description: Para capturar antes y después con los números exactos de un ticket, edita con sqlite3 el store de -uitest en el App Group del simulador; sin firma la app se cierra al abrir.
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "El ejemplo de un ticket en el store de -uitest"
---

Cuando ninguna semilla trae el caso (una devolución, una suscripción anual), sale en minutos sin tocar código:

1. Lanza una vez con `-uitest -uitest-reset -uitest-skip-onboarding -uitest-seed minimal` y cierra la app.
2. El store vivo es `YalaModel-UITest.store` en `data/Containers/Shared/AppGroup/<id>/Library/Application Support/`, no el de
   `Containers/Data/Application` (queda uno viejo si alguna vez se instaló sin firma). Hay un App Group por esquema: escribe
   en los dos. Con la app cerrada, `sqlite3` para cambiar filas, `wal_checkpoint(truncate)` y borra `-wal` y `-shm`.
3. Relanza con `-uitest -uitest-skip-onboarding`, sin `-uitest-reset`. Guarda el fichero: sirve igual para el «después».

El «antes» se compila en un `git worktree add --detach` de la base, con su propio DerivedData, mientras editas. **No uses
`CODE_SIGNING_ALLOWED=NO`**: sin App Group la app se cierra al abrir. Medido el 2026-12-29 (YAL-830).
