---
id: yala-skill-verify-y-security-md
status: done
priority: medium
area: tooling
created: 2026-12-24
updated: 2026-12-24
card: YAL-737
source: encargo 2026-12-24-yala-skill-verify-y-security-md
---

# Comprobación corta por zona (`/verify`) y `SECURITY.md`

Antes de cada commit se puede abrir el producto y mirar si el cambio funciona, con un comando por zona:

- **App:** `.claude/skills/verify/app.sh` abre Yala Dev en el simulador con datos sembrados y comprueba que una pantalla
  enseña el texto que se le pide.
- **Web, gateway y conector:** `.claude/skills/verify/servidor.sh` arranca en local el Worker que se despliega y llama a
  sus rutas principales, las que deben responder y las que deben rechazar.

`SECURITY.md`, en la raíz, dice cómo reportar un fallo (`admin@yala-app.pe`, sin issue público) y enlaza las reglas vigentes.

## Cada receta caza un error puesto a propósito (24-dic-2026, Mini)

| Zona | Error puesto | Qué dijo la receta | Tarda |
|---|---|---|---|
| Sitio | sin `apple-app-site-association` | «enlaces que abren la app»: 404 | 3 s |
| Yala web | `run_worker_first = false` | la página sale sin CSP | 14 s |
| Gateway | `/rates/live` sin su guard | 200 donde debía dar 401 | 14 s |
| Gateway | binding `DB` mal escrito | 500 donde debía dar 401 | 14 s |
| Conector | `PUBLIC_URL` con ruta | cae la prueba de configuración | 5 s |
| App | saldo de cuentas restando en vez de sumar | en el Panel no se ve «Saldo: S/ 3,794.00» | 3 min |
| App | cierre al arrancar | «la app se cerró sola» | 2 min |

Dos sondas se cambiaron por eso: la de la tarea programada del gateway seguía verde con la base de datos rota.

## Lo que queda fuera

App Attest real, notificaciones, entrar con una cuenta y las llamadas entre Workers. Lo dice la propia skill.
